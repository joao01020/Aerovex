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
    manager.max_deactivations_per_update = 1
    manager.max_unloads_per_update = 1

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
        "Register player observer"
    )

    for index in range(8):
        var coordinate := Vector2i(index + 5, 0)
        var record := registry.register_chunk(coordinate)

        check(
            catalog.register_scene(coordinate, scene),
            "Register regional scene"
        )

        check(
            loader.load_chunk(record, scene, config),
            "Prepare physical instance"
        )

        if index < 4:
            check(
                loader.activate_chunk(record, parent),
                "Prepare active region"
            )

    check(
        loader.get_instance_count() == 8,
        "Eight physical instances prepared"
    )

    check(
        parent.get_child_count() == 4,
        "Four active regions prepared"
    )

    var report := manager.update(parent, 0.0)

    check(
        report["accepted"],
        "Initial retention update accepted"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Initial update performs no deactivation"
    )

    check(
        report["unload_attempts"] == 0,
        "Initial update performs no unloading"
    )

    # Eligible regions must remain intact with zero budgets.
    manager.max_deactivations_per_update = 0
    manager.max_unloads_per_update = 0

    report = manager.update(parent, 3.0)

    check(
        report["deactivation_attempts"] == 0,
        "Zero automatic deactivation budget respected"
    )

    check(
        report["unload_attempts"] == 0,
        "Zero automatic unload budget respected"
    )

    check(
        report["deferred_deactivations"].size() == 4,
        "Four deactivations deferred"
    )

    check(
        report["deferred_unloads"].size() == 4,
        "Four unloads deferred"
    )

    check(
        loader.get_instance_count() == 8,
        "Zero budgets preserve all instances"
    )

    manager.max_deactivations_per_update = 1
    manager.max_unloads_per_update = 1

    var deactivated: Dictionary = {}
    var unloaded: Dictionary = {}

    # Process the first four eligible operations.
    for index in range(4):
        report = manager.update(parent, 0.0)

        check(
            report["accepted"],
            "Budgeted update accepted"
        )

        check(
            report["deactivation_attempts"] == 1,
            "One deactivation attempt per update"
        )

        check(
            report["unload_attempts"] == 1,
            "One unload attempt per update"
        )

        check(
            report["deactivated"].size() == 1,
            "One successful deactivation"
        )

        check(
            report["unloaded"].size() == 1,
            "One successful unload"
        )

        check(
            report["deferred_deactivations"].size()
            == 3 - index,
            "Remaining deactivations deferred"
        )

        check(
            report["deferred_unloads"].size()
            == 3 - index,
            "Remaining unloads deferred"
        )

        check(
            report["deactivation_failed"].is_empty(),
            "No deactivation failures"
        )

        check(
            report["unload_failed"].is_empty(),
            "No unload failures"
        )

        for coordinate in report["deactivated"]:
            check(
                not deactivated.has(coordinate),
                "Region deactivated only once"
            )

            deactivated[coordinate] = true

        for coordinate in report["unloaded"]:
            check(
                not unloaded.has(coordinate),
                "Region unloaded only once"
            )

            check(
                not deactivated.has(coordinate),
                "Newly detached region receives fresh retention"
            )

            unloaded[coordinate] = true

        check(
            loader.get_instance_count() == 7 - index,
            "Physical instance count decreases gradually"
        )

        check(
            parent.get_child_count() == 3 - index,
            "Active region count decreases gradually"
        )

    check(
        deactivated.size() == 4,
        "All active regions deactivated"
    )

    check(
        unloaded.size() == 4,
        "All initially detached regions unloaded"
    )

    check(
        loader.get_instance_count() == 4,
        "Four newly detached instances preserved"
    )

    report = manager.update(parent, 2.0)

    check(
        report["unload_attempts"] == 0,
        "Newly detached regions survive incomplete retention"
    )

    manager.max_unloads_per_update = 2

    report = manager.update(parent, 1.0)

    check(
        report["unload_attempts"] == 2,
        "Updated unload budget respected"
    )

    check(
        report["unloaded"].size() == 2,
        "Two physical instances released"
    )

    check(
        report["deferred_unloads"].size() == 2,
        "Two remaining instances deferred"
    )

    check(
        loader.get_instance_count() == 2,
        "Two physical instances remain"
    )

    report = manager.update(parent, 0.0)

    check(
        report["unload_attempts"] == 2,
        "Final unload budget respected"
    )

    check(
        report["unloaded"].size() == 2,
        "Final two instances released"
    )

    check(
        loader.get_instance_count() == 0,
        "All physical instances released"
    )

    check(
        registry.get_chunk_count() == 8,
        "All logical regions preserved"
    )

    check(
        catalog.get_scene_count() == 8,
        "All regional scenes preserved"
    )

    for record in registry.get_chunks():
        check(
            record.get_state() == ChunkState.State.UNLOADED,
            "Every region reaches unloaded state"
        )

    report = manager.update(parent, 60.0)

    check(
        report["deactivation_attempts"] == 0,
        "No redundant deactivation"
    )

    check(
        report["unload_attempts"] == 0,
        "No redundant unloading"
    )

    check(
        not manager.is_updating(),
        "Manager releases update lock"
    )

    parent.free()

    print(
        "[StreamingAutomaticBudgets] Passed: ",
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
