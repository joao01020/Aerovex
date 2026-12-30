extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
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

    check(manager.is_valid(), "Default configuration valid")

    check(
        not manager.unloading_enabled,
        "Unloading disabled by default"
    )

    check(
        manager.max_loads_per_update == 2,
        "Default load budget preserved"
    )

    check(
        manager.max_activations_per_update == 2,
        "Default activation budget preserved"
    )

    check(
        manager.max_deactivations_per_update == 1,
        "Default deactivation budget valid"
    )

    check(
        manager.max_unloads_per_update == 1,
        "Default unload budget valid"
    )

    validate_empty_report(manager.update(parent), true)

    for budget in [-100, -10, -1]:
        manager.max_deactivations_per_update = budget

        check(
            not manager.is_valid(),
            "Negative deactivation budget rejected"
        )

        var report := manager.update(parent)

        check(
            report["reason"] == "invalid_configuration",
            "Invalid deactivation configuration reported"
        )

        validate_empty_report(report, false)

        manager.max_deactivations_per_update = 1
        manager.max_unloads_per_update = budget

        check(
            not manager.is_valid(),
            "Negative unload budget rejected"
        )

        report = manager.update(parent)

        check(
            report["reason"] == "invalid_configuration",
            "Invalid unload configuration reported"
        )

        validate_empty_report(report, false)

        manager.max_unloads_per_update = 1

    for deactivation_budget in [0, 1, 2, 10]:
        for unload_budget in [0, 1, 2, 10]:
            manager.max_deactivations_per_update = (
                deactivation_budget
            )

            manager.max_unloads_per_update = unload_budget

            check(
                manager.is_valid(),
                "Nonnegative budget combination accepted"
            )

            validate_empty_report(
                manager.update(parent),
                true
            )

            check(
                manager.max_deactivations_per_update
                == deactivation_budget,
                "Deactivation budget preserved"
            )

            check(
                manager.max_unloads_per_update
                == unload_budget,
                "Unload budget preserved"
            )

    manager.max_deactivations_per_update = 0
    manager.max_unloads_per_update = 0

    manager.unloading_enabled = true

    check(
        manager.is_valid(),
        "Enabled unloading accepts zero budgets"
    )

    validate_empty_report(manager.update(parent), true)

    manager.max_deactivations_per_update = -1

    check(
        not manager.is_valid(),
        "Enabled unloading rejects negative budget"
    )

    validate_empty_report(manager.update(parent), false)

    manager.max_deactivations_per_update = 1
    manager.max_unloads_per_update = 1
    manager.unloading_enabled = false

    validate_empty_report(manager.update(null), false)

    check(
        not manager.is_updating(),
        "Rejected updates do not lock manager"
    )

    validate_empty_report(manager.update(parent), true)

    check(
        loader.get_instance_count() == 0,
        "Budget validation creates no instances"
    )

    check(
        registry.get_chunk_count() == 0,
        "Budget validation preserves registry"
    )

    check(
        parent.get_child_count() == 0,
        "Budget validation preserves scene tree"
    )

    parent.free()

    print(
        "[StreamingUnloadingBudget] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func validate_empty_report(
    report: Dictionary,
    accepted: bool
) -> void:
    check(
        report.get("accepted") == accepted,
        "Expected update acceptance"
    )

    for key in [
        "load_attempts",
        "activation_attempts",
        "deactivation_attempts",
        "unload_attempts"
    ]:
        check(
            report.has(key),
            "Report contains counter: " + key
        )

        check(
            report.get(key, -1) == 0,
            "Counter starts at zero: " + key
        )

    for key in [
        "loaded",
        "activated",
        "deactivated",
        "unloaded",
        "load_failed",
        "activation_failed",
        "deactivation_failed",
        "unload_failed",
        "missing_scenes",
        "deferred_loads",
        "deferred_activations",
        "deferred_deactivations",
        "deferred_unloads",
        "retry_deferred_loads",
        "retry_deferred_activations"
    ]:
        check(
            report.has(key),
            "Report contains collection: " + key
        )

        var collection = report.get(key)

        check(
            collection is Array and collection.is_empty(),
            "Collection starts empty: " + key
        )


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
