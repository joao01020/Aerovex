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
const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)
const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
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


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()

    var parent := Node3D.new()
    root.add_child(parent)

    var a := Vector2i(0, 0)
    var b := Vector2i(1, 0)
    var c := Vector2i(2, 0)
    var d := Vector2i(5, 0)

    var template := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(template) == OK, "Scene packed")
    template.free()

    for coordinate in [a, b, c, d]:
        registry.register_chunk(coordinate)

        check(
            catalog.register_scene(coordinate, scene),
            "Scene registered"
        )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = config.chunk_to_center(a)

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.position = config.chunk_to_center(d)

    check(
        observers.register_observer(player),
        "Player registered"
    )

    check(
        observers.register_observer(drone),
        "Drone registered"
    )

    var manager := StreamingManager.new(
        config,
        registry,
        observers,
        catalog,
        loader
    )

    check(
        not manager.prediction_enabled,
        "Prediction disabled by default"
    )

    manager.unloading_enabled = true
    manager.retention_margin = 0
    manager.max_loads_per_update = 1
    manager.predicted_chunks = {
        b: true,
        c: true
    }

    var report := manager.update(parent)

    check(report["accepted"], "Update accepted")

    check(
        report["preloaded"].is_empty(),
        "Disabled prediction ignored"
    )

    check(
        report["load_attempts"] == 1,
        "Initial budget respected"
    )

    manager.prediction_enabled = true

    report = manager.update(parent)

    check(
        report["preloaded"].is_empty(),
        "Real demand has priority"
    )

    check(
        report["load_attempts"] == 1,
        "Shared budget respected"
    )

    check(
        loader.get_instance_count() == 2,
        "Both real regions loaded"
    )

    manager.max_loads_per_update = 2
    manager.max_preloads_per_update = 1

    report = manager.update(parent)

    check(
        report["preloaded"].size() == 1,
        "Predictive budget respected"
    )

    check(
        report["load_attempts"] == 1,
        "Only one predictive load attempted"
    )

    check(
        registry.get_chunk(b).get_state()
            == ChunkState.State.LOADED,
        "Predicted region loaded but inactive"
    )

    var instance := loader.get_instance(b)

    if not is_instance_valid(instance):
        check(false, "Predicted instance exists")
        parent.free()
        quit(1)
        return

    check(true, "Predicted instance exists")

    var instance_id := instance.get_instance_id()

    check(
        instance.get_parent() == null,
        "Predicted instance remains detached"
    )

    report = manager.update(parent, 4.0)

    check(
        registry.get_chunk(b).get_state()
            == ChunkState.State.LOADED,
        "Prediction protected against unloading"
    )

    check(
        registry.get_chunk(c).get_state()
            == ChunkState.State.LOADED,
        "Second predicted region loaded"
    )

    check(
        report["preloaded"].size() == 1,
        "Second predictive update respects budget"
    )

    player.position = config.chunk_to_center(b)
    manager.predicted_chunks = {c: true}

    report = manager.update(parent, 0.2)

    check(
        b in report["activated"],
        "Real demand activates predicted region"
    )

    check(
        not b in report["loaded"],
        "No redundant reconstruction"
    )

    var active := loader.get_instance(b)

    check(
        is_instance_valid(active),
        "Activated instance exists"
    )

    if is_instance_valid(active):
        check(
            active.get_instance_id() == instance_id,
            "Physical identity preserved"
        )

        check(
            active.get_parent() == parent,
            "Predicted instance attached"
        )

    check(
        registry.get_chunk(d).get_state()
            == ChunkState.State.ACTIVE,
        "Independent drone demand preserved"
    )

    manager.predicted_chunks.clear()

    manager.update(parent, 0.2)
    manager.update(parent, 4.0)
    manager.update(parent, 4.0)
    manager.update(parent, 4.0)

    check(
        registry.get_chunk(c).get_state()
            == ChunkState.State.UNLOADED,
        "Obsolete prediction released"
    )

    check(
        loader.get_instance(c) == null,
        "Obsolete physical instance destroyed"
    )

    check(
        registry.get_chunk(a).get_state()
            == ChunkState.State.UNLOADED,
        "Previous player region released"
    )

    check(
        loader.get_instance_count() == 2,
        "Only required instances remain"
    )

    check(
        parent.get_child_count() == 2,
        "No duplicate active instances"
    )

    check(
        registry.get_chunk_count() == 4,
        "Regional registry preserved"
    )

    parent.free()

    print(
        "[StreamingPredictiveLoading] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
