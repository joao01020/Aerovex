extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const CityStreamingController = preload(
    "res://scripts/world/streaming/city_streaming_controller.gd"
)

var passed: int = 0
var failed: int = 0


class MockDrone extends Node3D:
    var stored: bool = true

    func is_stored() -> bool:
        return stored


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()

    var world := Node3D.new()
    root.add_child(world)

    var city := Node3D.new()
    world.add_child(city)

    var player := Node3D.new()
    world.add_child(player)

    var drone := MockDrone.new()
    world.add_child(drone)

    var a := Vector2i.ZERO
    var b := Vector2i(3, 0)
    var c := Vector2i(-3, 0)

    var visual_a := create_visual(city, config, a)
    var visual_b := create_visual(city, config, b)
    var visual_c := create_visual(city, config, c)

    var global_visual := create_visual(city, config, a)
    global_visual.set_meta("global_batch", true)

    var collision := StaticBody3D.new()
    city.add_child(collision)

    player.position = config.chunk_to_center(a)
    drone.position = config.chunk_to_center(b)

    var controller := CityStreamingController.new()
    controller.visual_handoff_enabled = true
    controller.player_radius = 0
    controller.drone_radius = 0

    city.add_child(controller)

    check(
        controller.initialize(city, config, player, drone),
        "Controller initialized"
    )

    controller.set_process(false)

    check(controller.visible, "Controller visible")

    check(
        controller.get_registered_chunk_count() == 3,
        "Three regions registered"
    )

    check(
        controller.get_loaded_chunk_count() == 1,
        "Initial region loaded"
    )

    check(
        controller.get_transferred_chunk_count() == 0,
        "No transfer before activation"
    )

    check(visual_a.visible, "Original A preserved")
    check(visual_b.visible, "Original B preserved")
    check(visual_c.visible, "Original C preserved")

    controller._update_streaming()

    check(
        controller.get_transferred_chunk_count() == 1,
        "Player region transferred"
    )

    check(not visual_a.visible, "Original A hidden")
    check(visual_b.visible, "Original B still visible")
    check(visual_c.visible, "Original C still visible")

    var instance_a := controller.get_node_or_null(
        "Chunk_0_0"
    ) as Node3D

    check(
        is_instance_valid(instance_a),
        "Streamed region A exists"
    )

    if is_instance_valid(instance_a):
        check(
            instance_a.is_visible_in_tree(),
            "Streamed region A visible"
        )

    drone.stored = false

    controller._update_streaming()

    check(
        visual_b.visible,
        "Original B preserved during loading"
    )

    controller._update_streaming()

    check(
        controller.get_transferred_chunk_count() == 2,
        "Independent drone region transferred"
    )

    check(not visual_b.visible, "Original B hidden")
    check(visual_c.visible, "Unrequested region preserved")

    drone.stored = true
    drone.position = config.chunk_to_center(c)

    controller._update_streaming()

    check(
        controller.get_loaded_chunk_count() == 2,
        "Stored drone requests no new region"
    )

    check(visual_c.visible, "Original C preserved")

    drone.stored = false

    controller._update_streaming()
    controller._update_streaming()

    check(
        controller.get_transferred_chunk_count() == 3,
        "All requested regions transferred"
    )

    check(not visual_c.visible, "Original C hidden")
    check(global_visual.visible, "Global geometry preserved")

    check(
        collision.get_parent() == city,
        "Collision preserved"
    )

    # Simulate loss of an active regional instance.
    if is_instance_valid(instance_a):
        instance_a.free()

    controller._update_streaming()

    check(
        visual_a.visible,
        "Original A restored after instance loss"
    )

    check(
        controller.get_transferred_chunk_count() == 2,
        "Lost transfer removed"
    )

    controller._update_streaming()

    check(
        controller.get_transferred_chunk_count() == 3,
        "Recovered region transferred again"
    )

    check(not visual_a.visible, "Recovered original hidden")

    controller._update_streaming()

    check(
        controller.get_child_count() == 3,
        "No duplicate regional instances"
    )

    # Remove the controller and verify fallback restoration.
    controller.free()

    check(visual_a.visible, "Original A restored on exit")
    check(visual_b.visible, "Original B restored on exit")
    check(visual_c.visible, "Original C restored on exit")
    check(global_visual.visible, "Global geometry unaffected")

    check(
        collision.get_parent() == city,
        "Collision unaffected by controller removal"
    )

    world.free()

    print(
        "[CityVisualHandoff] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func create_visual(
    city: Node3D,
    config: ChunkConfig,
    coordinate: Vector2i
) -> MultiMeshInstance3D:
    var visual := MultiMeshInstance3D.new()
    var multimesh := MultiMesh.new()

    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = BoxMesh.new()
    multimesh.instance_count = 1

    multimesh.set_instance_transform(
        0,
        Transform3D.IDENTITY
    )

    visual.multimesh = multimesh
    visual.position = config.chunk_to_center(coordinate)
    visual.set_meta("chunk_coordinate", coordinate)

    city.add_child(visual)

    return visual


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
