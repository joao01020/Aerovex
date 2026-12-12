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

const StreamingPlanner = preload(
    "res://scripts/world/streaming/streaming_planner.gd"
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
    var planner := StreamingPlanner.new()

    var manager := StreamingManager.new(
        config,
        registry,
        observers,
        catalog,
        loader
    )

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

    var active_coordinates: Array[Vector2i] = [
        Vector2i(5, 0),
        Vector2i(6, 0),
        Vector2i(7, 0)
    ]

    var loaded_coordinates: Array[Vector2i] = [
        Vector2i(8, 0),
        Vector2i(9, 0),
        Vector2i(10, 0)
    ]

    var candidates: Array[Vector2i] = []

    for coordinate in active_coordinates:
        var record := registry.register_chunk(coordinate)

        check(
            loader.load_chunk(record, scene, config),
            "Load active test region"
        )

        check(
            loader.activate_chunk(record, parent),
            "Activate test region"
        )

        candidates.append(coordinate)

    for coordinate in loaded_coordinates:
        var record := registry.register_chunk(coordinate)

        check(
            loader.load_chunk(record, scene, config),
            "Load detached test region"
        )

        candidates.append(coordinate)

    check(
        loader.get_instance_count() == 6,
        "Six physical instances prepared"
    )

    check(
        parent.get_child_count() == 3,
        "Three active instances prepared"
    )

    var plan := planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].size() == 3,
        "Three deactivation candidates"
    )

    check(
        plan["unload"].size() == 3,
        "Three unloading candidates"
    )

    check(
        manager._retention.update(
            registry, candidates, 0.0
        ),
        "Initialize retention tracking"
    )

    check(
        manager._retention.update(
            registry, candidates, 3.0
        ),
        "Complete retention period"
    )

    # Disabled unloading must prevent all execution.
    var report := create_execution_report()

    manager._execute_deactivations(parent, plan, 3, report)
    manager._execute_unloads(parent, plan, 3, report)

    check(
        report["deactivation_attempts"] == 0,
        "Disabled deactivation performs no attempts"
    )

    check(
        report["unload_attempts"] == 0,
        "Disabled unloading performs no attempts"
    )

    check(
        loader.get_instance_count() == 6,
        "Disabled unloading preserves instances"
    )

    manager.unloading_enabled = true

    # Zero budgets must defer eligible operations.
    report = create_execution_report()

    manager._execute_deactivations(parent, plan, 0, report)
    manager._execute_unloads(parent, plan, 0, report)

    check(
        report["deactivation_attempts"] == 0,
        "Zero deactivation budget respected"
    )

    check(
        report["unload_attempts"] == 0,
        "Zero unload budget respected"
    )

    check(
        report["deferred_deactivations"].size() == 3,
        "Three deactivations deferred"
    )

    check(
        report["deferred_unloads"].size() == 3,
        "Three unloads deferred"
    )

    check(
        loader.get_instance_count() == 6,
        "Zero budgets preserve physical instances"
    )

    # Independent budgets allow one operation each.
    report = create_execution_report()

    manager._execute_deactivations(parent, plan, 1, report)
    manager._execute_unloads(parent, plan, 1, report)

    check(
        report["deactivation_attempts"] == 1,
        "One deactivation attempt permitted"
    )

    check(
        report["unload_attempts"] == 1,
        "One unload attempt permitted"
    )

    check(
        report["deactivated"].size() == 1,
        "One region deactivated"
    )

    check(
        report["unloaded"].size() == 1,
        "One region unloaded"
    )

    check(
        report["deferred_deactivations"].size() == 2,
        "Remaining deactivations deferred"
    )

    check(
        report["deferred_unloads"].size() == 2,
        "Remaining unloads deferred"
    )

    check(
        report["deactivation_failed"].is_empty(),
        "No deactivation failures"
    )

    check(
        report["unload_failed"].is_empty(),
        "No unloading failures"
    )

    check(
        parent.get_child_count() == 2,
        "One active instance detached"
    )

    check(
        loader.get_instance_count() == 5,
        "One physical instance destroyed"
    )

    var deactivated: Vector2i = report["deactivated"][0]
    var unloaded: Vector2i = report["unloaded"][0]

    check(
        registry.get_chunk(deactivated).get_state()
        == ChunkState.State.LOADED,
        "Deactivated region remains loaded"
    )

    check(
        registry.get_chunk(unloaded).get_state()
        == ChunkState.State.UNLOADED,
        "Unloaded region reaches unloaded state"
    )

    check(
        loader.has_instance(deactivated),
        "Deactivated instance remains available"
    )

    check(
        not loader.has_instance(unloaded),
        "Unloaded instance no longer exists"
    )

    check(
        not manager._retention.can_release(
            registry.get_chunk(deactivated)
        ),
        "Deactivation resets retention eligibility"
    )

    # Stale plans must not bypass current observer demand.
    var protected_coordinate := Vector2i(6, 0)

    player.position = config.chunk_to_center(
        protected_coordinate
    )

    report = create_execution_report()

    manager._execute_deactivations(parent, plan, 3, report)

    check(
        registry.get_chunk(protected_coordinate).get_state()
        == ChunkState.State.ACTIVE,
        "Returning demand prevents deactivation"
    )

    check(
        protected_coordinate not in report["deactivated"],
        "Stale plan cannot release required region"
    )

    # Losing all observers must suspend release.
    player.enabled = false

    report = create_execution_report()

    manager._execute_deactivations(parent, plan, 3, report)
    manager._execute_unloads(parent, plan, 3, report)

    check(
        report["deactivation_attempts"] == 0,
        "Observer loss prevents deactivation attempts"
    )

    check(
        report["unload_attempts"] == 0,
        "Observer loss prevents unload attempts"
    )

    check(
        registry.get_chunk_count() == 6,
        "Execution preserves logical registry"
    )

    test_execution_failures()

    parent.free()

    print(
        "[StreamingUnloadingExecution] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func test_execution_failures() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()
    var planner := StreamingPlanner.new()

    var manager := StreamingManager.new(
        config, registry, observers, catalog, loader
    )

    manager.unloading_enabled = true

    var parent := Node3D.new()
    root.add_child(parent)

    var template := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(template) == OK, "Pack failure test scene")
    template.free()

    var player := StreamingObserver.new(&"player")
    player.radius = 0

    check(
        observers.register_observer(player),
        "Register failure test observer"
    )

    var a := Vector2i(5, 0)
    var b := Vector2i(6, 0)
    var c := Vector2i(8, 0)
    var d := Vector2i(9, 0)

    var coordinates: Array[Vector2i] = [a, b, c, d]

    for coordinate in coordinates:
        var record := registry.register_chunk(coordinate)

        check(
            loader.load_chunk(record, scene, config),
            "Prepare failure test instance"
        )

        if coordinate == a or coordinate == b:
            check(
                loader.activate_chunk(record, parent),
                "Prepare active failure test instance"
            )

    var plan := planner.create_plan(
        registry, observers, config, true, 1
    )

    manager._retention.update(registry, coordinates, 0.0)
    manager._retention.update(registry, coordinates, 3.0)

    var active_record := registry.get_chunk(a)
    var loaded_record := registry.get_chunk(c)

    var active_token := active_record.acquire_transition_lock()
    var loaded_token := loaded_record.acquire_transition_lock()

    check(active_token != null, "Lock active region")
    check(loaded_token != null, "Lock loaded region")

    var report := create_execution_report()

    manager._execute_deactivations(parent, plan, 1, report)
    manager._execute_unloads(parent, plan, 1, report)

    check(
        report["deactivation_attempts"] == 1,
        "Failed deactivation consumes budget"
    )

    check(
        report["unload_attempts"] == 1,
        "Failed unloading consumes budget"
    )

    check(
        a in report["deactivation_failed"],
        "Deactivation failure reported"
    )

    check(
        c in report["unload_failed"],
        "Unload failure reported"
    )

    check(
        b in report["deferred_deactivations"],
        "Failure preserves deactivation budget limit"
    )

    check(
        d in report["deferred_unloads"],
        "Failure preserves unload budget limit"
    )

    check(
        loader.get_instance_count() == 4,
        "Failed operations preserve physical instances"
    )

    check(
        active_record.release_transition_lock(active_token),
        "Release active region lock"
    )

    check(
        loaded_record.release_transition_lock(loaded_token),
        "Release loaded region lock"
    )

    # Change demand during the first successful deactivation.
    active_record.state_changed.connect(
        func(_coordinate: Vector2i, _previous: int, current: int):
            if current == ChunkState.State.LOADED:
                player.position = config.chunk_to_center(b),
        CONNECT_ONE_SHOT
    )

    report = create_execution_report()

    manager._execute_deactivations(parent, plan, 2, report)

    check(
        a in report["deactivated"],
        "Previously failed region can deactivate"
    )

    check(
        b not in report["deactivated"],
        "Callback demand protects subsequent region"
    )

    check(
        registry.get_chunk(b).get_state()
        == ChunkState.State.ACTIVE,
        "Required region remains active"
    )

    check(
        report["deactivation_attempts"] == 1,
        "Protected region consumes no attempt"
    )

    # Acquire a pin during another region's unloading.
    loaded_record.state_changed.connect(
        func(_coordinate: Vector2i, _previous: int, current: int):
            if current == ChunkState.State.UNLOADING:
                registry.get_chunk(d).pin(&"mission"),
        CONNECT_ONE_SHOT
    )

    report = create_execution_report()

    manager._execute_unloads(parent, plan, 2, report)

    check(
        c in report["unloaded"],
        "Previously failed region can unload"
    )

    check(
        registry.get_chunk(d).is_pinned(),
        "Callback acquires mission protection"
    )

    check(
        d not in report["unloaded"],
        "Callback pin prevents subsequent unloading"
    )

    check(
        loader.has_instance(d),
        "Pinned physical instance preserved"
    )

    check(
        report["unload_attempts"] == 1,
        "Pinned region consumes no attempt"
    )

    check(
        loader.get_instance_count() == 3,
        "Only one physical instance destroyed"
    )

    check(
        registry.get_chunk_count() == 4,
        "Failure handling preserves logical registry"
    )

    parent.free()


func create_execution_report() -> Dictionary:
    return {
        "deactivation_attempts": 0,
        "unload_attempts": 0,
        "deactivated": [],
        "unloaded": [],
        "deactivation_failed": [],
        "unload_failed": [],
        "deferred_deactivations": [],
        "deferred_unloads": []
    }


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
