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

var nested_attempted: bool = false
var nested_report: Dictionary = {}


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

    var valid_scene := create_scene(Node3D.new())
    var invalid_scene := create_scene(Node.new())

    if valid_scene == null or invalid_scene == null:
        check(false, "Test scenes created")
        parent.free()
        finish()
        return

    var a := Vector2i.ZERO
    var b := Vector2i(2, 0)
    var c := Vector2i(4, 0)

    var invalid_chunk := registry.register_chunk(a)
    var shared_chunk := registry.register_chunk(b)
    var mission_chunk := registry.register_chunk(c)

    check(
        catalog.register_scene(a, invalid_scene),
        "Incompatible scene registered"
    )

    check(
        catalog.register_scene(b, valid_scene),
        "Shared scene registered"
    )

    check(
        catalog.register_scene(c, valid_scene),
        "Mission scene registered"
    )

    check(
        invalid_chunk.pin(&"test"),
        "Incompatible chunk pinned"
    )

    check(
        mission_chunk.pin(&"mission"),
        "Mission chunk pinned"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = config.chunk_to_center(b)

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

    manager.max_loads_per_update = 0
    manager.max_activations_per_update = 0

    var paused := manager.update(parent)

    check(paused["accepted"], "Zero budget accepted")

    check(
        paused["load_attempts"] == 0,
        "Zero budget prevents loading"
    )

    check(
        paused["deferred_loads"].size() == 3,
        "Three required loads deferred"
    )

    check(
        loader.get_instance_count() == 0,
        "Zero budget creates no instances"
    )

    var callback := func(
        _coordinate: Vector2i,
        _previous: int,
        current: int
    ) -> void:
        if current != ChunkState.State.LOADING:
            return

        nested_attempted = true
        nested_report = manager.update(parent)

    shared_chunk.state_changed.connect(callback)

    manager.max_loads_per_update = 3

    var first := manager.update(parent)

    check(first["accepted"], "First update accepted")

    check(
        first["load_attempts"] == 3,
        "Failed attempt consumes load budget"
    )

    check(
        first["load_failed"].has(a),
        "Incompatible scene failure reported"
    )

    check(
        first["loaded"].size() == 2,
        "Independent valid chunks loaded"
    )

    check(
        invalid_chunk.get_state() == ChunkState.State.UNLOADED,
        "Failed chunk returns to unloaded"
    )

    check(
        loader.get_instance_count() == 2,
        "Overlapping observers create one shared instance"
    )

    check(
        nested_attempted,
        "Nested update attempted"
    )

    check(
        not nested_report.get("accepted", true),
        "Nested update rejected"
    )

    check(
        nested_report.get("reason", "") == "update_in_progress",
        "Nested rejection reason reported"
    )

    shared_chunk.state_changed.disconnect(callback)

    check(
        invalid_chunk.unpin(&"test"),
        "Failed chunk demand removed"
    )

    var activation_paused := manager.update(parent)

    check(
        activation_paused["activation_attempts"] == 0,
        "Zero activation budget respected"
    )

    check(
        activation_paused["deferred_activations"].size() == 2,
        "Both activations deferred"
    )

    check(
        parent.get_child_count() == 0,
        "Deferred instances remain detached"
    )

    manager.max_activations_per_update = 1

    var second := manager.update(parent)

    check(
        second["activated"].size() == 1,
        "One activation performed"
    )

    check(
        second["deferred_activations"].size() == 1,
        "Remaining activation deferred"
    )

    var third := manager.update(parent)

    check(
        third["activated"].size() == 1,
        "Remaining chunk activated"
    )

    check(
        parent.get_child_count() == 2,
        "Two active physical chunks"
    )

    check(
        shared_chunk.get_state() == ChunkState.State.ACTIVE,
        "Shared observer chunk active"
    )

    check(
        mission_chunk.get_state() == ChunkState.State.ACTIVE,
        "Mission chunk active"
    )

    var mission_instance := loader.get_instance(c)

    if not is_instance_valid(mission_instance):
        check(false, "Mission instance exists")
        parent.free()
        finish()
        return

    mission_instance.free()

    # Manager must reconcile before creating its next plan.
    var recovery := manager.update(parent)

    check(
        recovery["loaded"].has(c),
        "Manager reloads destroyed mission chunk"
    )

    check(
        mission_chunk.get_state() == ChunkState.State.LOADED,
        "Recovered mission chunk loaded"
    )

    check(
        mission_chunk.is_pinned(),
        "Mission pin survives coordinated recovery"
    )

    check(
        mission_chunk.get_pin_count() == 1,
        "Mission pin count preserved"
    )

    check(
        shared_chunk.get_state() == ChunkState.State.ACTIVE,
        "Independent shared chunk preserved"
    )

    var recovered := manager.update(parent)

    check(
        recovered["activated"].has(c),
        "Recovered mission chunk activated"
    )

    check(
        mission_chunk.get_state() == ChunkState.State.ACTIVE,
        "Mission chunk returns to active"
    )

    check(
        loader.get_instance_count() == 2,
        "Recovery preserves correct instance count"
    )

    check(
        parent.get_child_count() == 2,
        "Recovery creates no duplicate world nodes"
    )

    check(
        not manager.is_updating(),
        "Manager returns to idle state"
    )

    parent.free()

    finish()


func create_scene(node: Node) -> PackedScene:
    var scene := PackedScene.new()
    var result := scene.pack(node)

    node.free()

    if result != OK:
        return null

    return scene


func finish() -> void:
    print(
        "[StreamingManagerResilience] Passed: ",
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
