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


func run_tests() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()

    var manager := StreamingManager.new(
        config, registry, observers, catalog, loader
    )

    manager.unloading_enabled = true
    manager.max_deactivations_per_update = 3
    manager.max_unloads_per_update = 3

    var parent := Node3D.new()
    root.add_child(parent)

    var template := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(template) == OK, "Pack region scene")
    template.free()

    var player := StreamingObserver.new(&"player")
    player.radius = 0

    check(
        observers.register_observer(player),
        "Register observer"
    )

    var a := Vector2i(5, 0)
    var b := Vector2i(6, 0)
    var c := Vector2i(7, 0)

    var coordinates: Array[Vector2i] = [a, b, c]

    for coordinate in coordinates:
        var record := registry.register_chunk(coordinate)

        check(
            catalog.register_scene(coordinate, scene),
            "Register scene"
        )

        check(
            loader.load_chunk(record, scene, config),
            "Prepare physical instance"
        )

        if coordinate != c:
            check(
                loader.activate_chunk(record, parent),
                "Prepare active instance"
            )

    check(
        loader.get_instance_count() == 3,
        "Three physical instances prepared"
    )

    var first_record := registry.get_chunk(a)

    first_record.state_changed.connect(
        func(_coordinate: Vector2i, _previous: int, current: int):
            if current == ChunkState.State.LOADED:
                parent.queue_free(),
        CONNECT_ONE_SHOT
    )

    manager.update(parent, 0.0)

    var report := manager.update(parent, 3.0)

    check(
        report["accepted"],
        "Update accepted before parent invalidation"
    )

    check(
        parent.is_queued_for_deletion(),
        "Callback invalidates parent"
    )

    check(
        a in report["deactivated"],
        "First deactivation completes"
    )

    check(
        report["deactivation_attempts"] == 1,
        "Parent invalidation stops further deactivation"
    )

    check(
        report["unload_attempts"] == 0,
        "Parent invalidation stops unloading"
    )

    check(
        registry.get_chunk(b).get_state()
        == ChunkState.State.ACTIVE,
        "Second active region remains unchanged"
    )

    check(
        registry.get_chunk(c).get_state()
        == ChunkState.State.LOADED,
        "Detached region remains loaded"
    )

    check(
        loader.has_instance(c),
        "Detached physical instance preserved"
    )

    check(
        loader.get_instance_count() == 3,
        "No physical instance destroyed"
    )

    check(
        report["deactivation_failed"].is_empty(),
        "Invalid parent causes no additional failed attempts"
    )

    check(
        not manager.is_updating(),
        "Manager releases update lock"
    )

    report = manager.update(parent, 30.0)

    check(
        not report["accepted"],
        "Invalid parent update rejected"
    )

    check(
        report["reason"] == "invalid_parent",
        "Invalid parent reason reported"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Rejected update performs no deactivation"
    )

    check(
        report["unload_attempts"] == 0,
        "Rejected update performs no unloading"
    )

    await process_frame

    print(
        "[StreamingUnloadingParentSafety] Passed: ",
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
