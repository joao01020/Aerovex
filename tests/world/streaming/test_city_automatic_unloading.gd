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
    var b := Vector2i(5, 0)

    var visual_a := create_visual(city, config, a)
    var visual_b := create_visual(city, config, b)

    var global_visual := create_visual(city, config, a)
    global_visual.set_meta("global_batch", true)

    var collision := StaticBody3D.new()
    city.add_child(collision)

    player.position = config.chunk_to_center(a)
    drone.position = config.chunk_to_center(a)

    var controller := CityStreamingController.new()

    check(
        not controller.unloading_enabled,
        "Unloading disabled by default"
    )

    controller.unloading_enabled = true
    controller.visual_handoff_enabled = true
    controller.player_radius = 0
    controller.drone_radius = 0

    city.add_child(controller)

    if not controller.initialize(city, config, player, drone):
        check(false, "Controller initialized")
        world.free()
        quit(1)
        return

    check(true, "Controller initialized")

    controller.set_process(false)
    controller._update_streaming()

    check(
        controller.get_transferred_chunk_count() == 1,
        "Initial region transferred"
    )

    check(not visual_a.visible, "Original A hidden")

    var original := controller.get_node_or_null(
        "Chunk_0_0"
    ) as Node3D

    if not is_instance_valid(original):
        check(false, "Initial instance exists")
        world.free()
        quit(1)
        return

    check(true, "Initial instance exists")

    var original_id := original.get_instance_id()
    var reference: WeakRef = weakref(original)

    # Move player away while drone protects region A.
    drone.stored = false
    player.position = config.chunk_to_center(b)

    controller._process(0.2)
    controller._process(0.2)
    controller._process(4.0)

    check(
        controller.get_transferred_chunk_count() == 2,
        "Independent observers protect both regions"
    )

    check(not visual_a.visible, "Drone region remains transferred")
    check(not visual_b.visible, "Player region transferred")

    # Store drone and begin retention countdown.
    drone.stored = true

    controller._process(0.2)
    controller._process(2.0)

    check(
        controller.get_transferred_chunk_count() == 2,
        "Retention prevents premature deactivation"
    )

    controller._process(1.1)

    check(
        controller.get_transferred_chunk_count() == 1,
        "Distant region deactivated"
    )

    check(visual_a.visible, "Original A restored")
    check(not visual_b.visible, "Player region remains transferred")

    check(
        controller.get_loaded_chunk_count() == 2,
        "Detached instance retained temporarily"
    )

    check(
        original.get_parent() == null,
        "Original streamed instance detached"
    )

    controller._process(2.0)

    check(
        reference.get_ref() != null,
        "Physical instance retained during grace period"
    )

    controller._process(1.1)

    check(
        reference.get_ref() == null,
        "Distant physical instance destroyed"
    )

    check(
        controller.get_loaded_chunk_count() == 1,
        "Only required region remains loaded"
    )

    check(
        controller.get_registered_chunk_count() == 2,
        "Regional catalog preserved"
    )

    check(visual_a.visible, "Fallback remains visible")

    # Return and reconstruct region A.
    player.position = config.chunk_to_center(a)

    controller._process(0.2)
    controller._process(0.2)

    var replacement := controller.get_node_or_null(
        "Chunk_0_0"
    ) as Node3D

    check(
        is_instance_valid(replacement),
        "Region reconstructed"
    )

    if is_instance_valid(replacement):
        check(
            replacement.get_instance_id() != original_id,
            "Replacement has new identity"
        )

        check(
            replacement.is_visible_in_tree(),
            "Replacement visible"
        )

    check(not visual_a.visible, "Fallback transferred again")

    check(
        controller.get_child_count() == 2,
        "No duplicate active regions"
    )

    check(global_visual.visible, "Global geometry preserved")

    check(
        collision.get_parent() == city,
        "Collision preserved"
    )

    controller.free()

    check(visual_a.visible, "Original A restored on exit")
    check(visual_b.visible, "Original B restored on exit")

    world.free()

    print(
        "[CityAutomaticUnloading] Passed: ",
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
