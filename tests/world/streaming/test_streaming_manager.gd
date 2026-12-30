extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const ChunkCatalog = preload(
    "res://scripts/world/streaming/chunk_catalog.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

const StreamingManager = preload(
    "res://scripts/world/streaming/streaming_manager.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()

    var manager := StreamingManager.new(
        config,
        registry,
        observers,
        catalog,
        loader
    )

    var parent := Node3D.new()
    root.add_child(parent)

    var scene_root := Node3D.new()
    var scene := PackedScene.new()
    var pack_result := scene.pack(scene_root)

    scene_root.free()

    if pack_result != OK:
        check(false, "Test scene packing")
        parent.free()
        finish()
        return

    var a := Vector2i(0, 0)
    var b := Vector2i(2, 0)
    var c := Vector2i(4, 0)
    var d := Vector2i(6, 0)
    var e := Vector2i(8, 0)

    var player_chunk := registry.register_chunk(a)
    var drone_chunk := registry.register_chunk(b)
    var mission_chunk := registry.register_chunk(c)
    var distant_chunk := registry.register_chunk(d)
    var missing_chunk := registry.register_chunk(e)

    for coordinate in [a, b, c, d]:
        check(
            catalog.register_scene(coordinate, scene),
            "Scene registered for %s" % str(coordinate)
        )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = config.chunk_to_center(a)

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.position = config.chunk_to_center(b)

    check(
        observers.register_observer(player),
        "Player observer registered"
    )

    check(
        observers.register_observer(drone),
        "Drone observer registered"
    )

    check(
        mission_chunk.pin(&"mission"),
        "Mission chunk pinned"
    )

    check(
        missing_chunk.pin(&"missing_resource"),
        "Missing scene chunk pinned"
    )

    check(
        manager.is_valid(),
        "Manager configuration valid"
    )

    check(
        not manager.is_updating(),
        "Manager initially idle"
    )

    check(
        not manager.update(null)["accepted"],
        "Null parent rejected"
    )

    var detached_parent := Node3D.new()

    check(
        not manager.update(detached_parent)["accepted"],
        "Detached parent rejected"
    )

    detached_parent.free()

    check(
        loader.get_instance_count() == 0,
        "Rejected updates create no instances"
    )

    manager.max_loads_per_update = -1

    check(
        not manager.is_valid(),
        "Negative load budget rejected"
    )

    check(
        not manager.update(parent)["accepted"],
        "Invalid configuration update rejected"
    )

    manager.max_loads_per_update = 2
    manager.max_activations_per_update = 2

    # First update: two loads, no activations.
    var first := manager.update(parent)

    check(first["accepted"], "First update accepted")

    check(
        first["load_attempts"] == 2,
        "First update respects load budget"
    )

    check(
        first["activation_attempts"] == 0,
        "First update has no activation attempts"
    )

    check(
        first["loaded"].size() == 2,
        "Two chunks loaded"
    )

    check(
        first["activated"].is_empty(),
        "New chunks not activated immediately"
    )

    check(
        first["deferred_loads"].size() == 1,
        "One required load deferred"
    )

    check(
        first["missing_scenes"].has(e),
        "Missing scene reported"
    )

    check(
        first["load_failed"].is_empty(),
        "Missing scene not counted as load failure"
    )

    check(
        loader.get_instance_count() == 2,
        "Two physical instances created"
    )

    check(
        parent.get_child_count() == 0,
        "Loaded chunks remain detached"
    )

    check(
        distant_chunk.get_state() == ChunkState.State.UNLOADED,
        "Unnecessary chunk remains unloaded"
    )

    check(
        missing_chunk.get_state() == ChunkState.State.UNLOADED,
        "Missing scene record remains unloaded"
    )

    # Second update: activate two and load the remaining chunk.
    var second := manager.update(parent)

    check(second["accepted"], "Second update accepted")

    check(
        second["activation_attempts"] == 2,
        "Second update respects activation budget"
    )

    check(
        second["activated"].size() == 2,
        "Two previously loaded chunks activated"
    )

    check(
        second["loaded"].size() == 1,
        "Remaining required chunk loaded"
    )

    check(
        loader.get_instance_count() == 3,
        "Three required instances exist"
    )

    check(
        parent.get_child_count() == 2,
        "Two chunks attached to world"
    )

    # Third update: activate the final required chunk.
    var third := manager.update(parent)

    check(
        third["activated"].size() == 1,
        "Final required chunk activated"
    )

    check(
        third["load_attempts"] == 0,
        "No unnecessary loading attempts"
    )

    check(
        player_chunk.get_state() == ChunkState.State.ACTIVE,
        "Player chunk active"
    )

    check(
        drone_chunk.get_state() == ChunkState.State.ACTIVE,
        "Drone chunk active"
    )

    check(
        mission_chunk.get_state() == ChunkState.State.ACTIVE,
        "Pinned mission chunk active"
    )

    check(
        mission_chunk.is_pinned(),
        "Mission pin preserved"
    )

    check(
        parent.get_child_count() == 3,
        "Three required chunks attached"
    )

    # Stable update must not duplicate instances.
    var stable := manager.update(parent)

    check(
        stable["load_attempts"] == 0,
        "Stable update performs no loads"
    )

    check(
        stable["activation_attempts"] == 0,
        "Stable update performs no activations"
    )

    check(
        loader.get_instance_count() == 3,
        "Stable update creates no duplicates"
    )

    # Move the drone to another registered region.
    drone.position = config.chunk_to_center(d)

    var moved := manager.update(parent)

    check(
        moved["loaded"].has(d),
        "Drone movement requests new region"
    )

    check(
        distant_chunk.get_state() == ChunkState.State.LOADED,
        "New drone region loaded"
    )

    var moved_activation := manager.update(parent)

    check(
        moved_activation["activated"].has(d),
        "New drone region activated"
    )

    check(
        distant_chunk.get_state() == ChunkState.State.ACTIVE,
        "New drone region active"
    )

    check(
        player_chunk.get_state() == ChunkState.State.ACTIVE,
        "Player region preserved during drone movement"
    )

    check(
        mission_chunk.get_state() == ChunkState.State.ACTIVE,
        "Mission region preserved during drone movement"
    )

    check(
        drone_chunk.get_state() == ChunkState.State.ACTIVE,
        "Previous drone region retained without unloading"
    )

    check(
        parent.get_child_count() == 4,
        "Four physical chunks attached"
    )

    check(
        not manager.is_updating(),
        "Manager returns to idle state"
    )

    parent.free()

    finish()


func finish() -> void:
    print(
        "[StreamingManager] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
