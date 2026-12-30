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
    city.name = "City"
    world.add_child(city)

    var player := Node3D.new()
    player.name = "Player"
    world.add_child(player)

    var drone := MockDrone.new()
    drone.name = "Drone"
    world.add_child(drone)

    var a := Vector2i.ZERO
    var b := Vector2i(3, 0)
    var c := Vector2i(-3, 0)

    var visual_a := create_visual(city, config, a)
    var visual_b := create_visual(city, config, b)
    var visual_c := create_visual(city, config, c)

    player.position = config.chunk_to_center(a)
    drone.position = config.chunk_to_center(b)

    var controller := CityStreamingController.new()

    controller.name = "CityStreamingController"
    controller.player_radius = 0
    controller.drone_radius = 0

    city.add_child(controller)

    check(
        not controller.is_initialized(),
        "Controller initially uninitialized"
    )

    check(
        not controller.is_processing(),
        "Processing disabled before initialization"
    )

    check(
        not controller.visible,
        "Validation controller hidden"
    )

    check(
        not controller.initialize(city, config, null, drone),
        "Missing player rejected"
    )

    check(
        not controller.initialize(city, config, player, null),
        "Missing drone rejected"
    )

    check(
        not controller.initialize(city, null, player, drone),
        "Missing configuration rejected"
    )

    check(
        controller.initialize(city, config, player, drone),
        "Controller initialized"
    )

    check(
        controller.is_initialized(),
        "Initialization state preserved"
    )

    check(
        controller.is_processing(),
        "Processing enabled"
    )

    check(
        controller.get_registered_chunk_count() == 3,
        "Three regional scenes registered"
    )

    check(
        controller.get_loaded_chunk_count() == 1,
        "Only player region loaded initially"
    )

    check(
        not controller.initialize(city, config, player, drone),
        "Repeated initialization rejected"
    )

    # Activate the player's region.
    controller._update_streaming()

    check(
        controller.get_child_count() == 1,
        "Player region activated"
    )

    check(
        controller.get_loaded_chunk_count() == 1,
        "Stored drone requests no distant region"
    )

    # Deploy the drone independently.
    drone.stored = false

    controller._update_streaming()

    check(
        controller.get_loaded_chunk_count() == 2,
        "Deployed drone requests its own region"
    )

    controller._update_streaming()

    check(
        controller.get_child_count() == 2,
        "Player and drone regions active"
    )

    check(
        player.position == config.chunk_to_center(a),
        "Player position preserved"
    )

    check(
        drone.position == config.chunk_to_center(b),
        "Drone position preserved"
    )

    # Store the drone and move its inactive representation.
    drone.stored = true
    drone.position = config.chunk_to_center(c)

    controller._update_streaming()

    check(
        controller.get_loaded_chunk_count() == 2,
        "Stored drone does not request new regions"
    )

    # Deploy the drone in a different region.
    drone.stored = false

    controller._update_streaming()

    check(
        controller.get_loaded_chunk_count() == 3,
        "Redeployed drone requests new region"
    )

    controller._update_streaming()

    check(
        controller.get_child_count() == 3,
        "All requested regions activated"
    )

    controller._update_streaming()

    check(
        controller.get_loaded_chunk_count() == 3,
        "Repeated update creates no duplicate instances"
    )

    check(
        controller.get_child_count() == 3,
        "Repeated update creates no duplicate children"
    )

    check(
        visual_a.is_visible_in_tree(),
        "Original region A remains visible"
    )

    check(
        visual_b.is_visible_in_tree(),
        "Original region B remains visible"
    )

    check(
        visual_c.is_visible_in_tree(),
        "Original region C remains visible"
    )

    check(
        visual_a.get_parent() == city,
        "Original geometry remains attached"
    )

    for chunk in controller.get_children():
        check(
            not chunk.is_visible_in_tree(),
            "Streamed region hidden during validation"
        )

    world.free()

    print(
        "[CityStreamingController] Passed: ",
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
