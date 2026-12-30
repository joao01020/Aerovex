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

    var parent := Node3D.new()
    root.add_child(parent)

    var template := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(template) == OK, "Pack region scene")
    template.free()

    var coordinate := Vector2i.ZERO
    var record := registry.register_chunk(coordinate)

    check(
        catalog.register_scene(coordinate, scene),
        "Register region scene"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0

    check(
        observers.register_observer(player),
        "Register player observer"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Region starts unloaded"
    )

    var report := manager.update(parent, 0.0)

    check(report["accepted"], "Initial update accepted")

    check(
        coordinate in report["loaded"],
        "Region loaded automatically"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Region reaches loaded state"
    )

    report = manager.update(parent, 0.0)

    check(
        coordinate in report["activated"],
        "Region activated automatically"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Region reaches active state"
    )

    check(
        parent.get_child_count() == 1,
        "Active region attached to scene tree"
    )

    # Disabled unloading preserves distant regions.
    player.position = config.chunk_to_center(Vector2i(5, 0))

    report = manager.update(parent, 30.0)

    check(
        report["deactivation_attempts"] == 0,
        "Disabled unloading prevents deactivation"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Disabled unloading preserves active region"
    )

    manager.unloading_enabled = true

    # Spatial retention protects neighboring regions.
    player.position = config.chunk_to_center(Vector2i(1, 0))

    report = manager.update(parent, 30.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Spatial retention preserves neighboring region"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Retained region consumes no budget"
    )

    # Move outside the retention margin.
    player.position = config.chunk_to_center(Vector2i(5, 0))

    report = manager.update(parent, 10.0)

    check(
        report["deactivation_attempts"] == 0,
        "First distant observation starts retention"
    )

    report = manager.update(parent, 1.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Region survives first retention second"
    )

    report = manager.update(parent, 1.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Region survives second retention second"
    )

    report = manager.update(parent, 0.5)

    check(
        report["deactivation_attempts"] == 0,
        "Region survives incomplete retention period"
    )

    report = manager.update(parent, 0.5)

    check(
        coordinate in report["deactivated"],
        "Region deactivated after retention"
    )

    check(
        report["deactivation_attempts"] == 1,
        "Automatic deactivation consumes one attempt"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Deactivated region remains loaded"
    )

    check(
        parent.get_child_count() == 0,
        "Deactivated region detached"
    )

    check(
        loader.get_instance_count() == 1,
        "Physical instance preserved after deactivation"
    )

    check(
        report["unload_attempts"] == 0,
        "No immediate unloading after deactivation"
    )

    # Detached regions receive a separate retention period.
    report = manager.update(parent, 2.0)

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Detached region survives second retention period"
    )

    report = manager.update(parent, 1.0)

    check(
        coordinate in report["unloaded"],
        "Region unloaded automatically"
    )

    check(
        report["unload_attempts"] == 1,
        "Automatic unloading consumes one attempt"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Region returns to unloaded state"
    )

    check(
        loader.get_instance_count() == 0,
        "Physical instance released"
    )

    check(
        not loader.has_instance(coordinate),
        "Unloaded region has no physical instance"
    )

    check(
        registry.get_chunk_count() == 1,
        "Logical region remains registered"
    )

    check(
        catalog.has_scene(coordinate),
        "Region scene remains available"
    )

    report = manager.update(parent, 30.0)

    check(
        report["unload_attempts"] == 0,
        "Already unloaded region is not released again"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Unloaded region is not deactivated"
    )

    check(
        report["load_attempts"] == 0,
        "Distant unloaded region is not loaded"
    )

    check(
        not manager.is_updating(),
        "Manager releases update lock"
    )

    test_retention_interruptions()

    parent.free()

    print(
        "[StreamingAutomaticUnloading] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func test_retention_interruptions() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()

    var manager := StreamingManager.new(
        config, registry, observers, catalog, loader
    )

    manager.unloading_enabled = true

    var parent := Node3D.new()
    root.add_child(parent)

    var template := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(template) == OK, "Pack interruption scene")
    template.free()

    var coordinate := Vector2i.ZERO
    var record := registry.register_chunk(coordinate)

    check(
        catalog.register_scene(coordinate, scene),
        "Register interruption scene"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.enabled = false

    check(
        observers.register_observer(player),
        "Register interruption player"
    )

    check(
        observers.register_observer(drone),
        "Register interruption drone"
    )

    manager.update(parent, 0.0)
    manager.update(parent, 0.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Interruption region starts active"
    )

    var original_id := loader.get_instance(
        coordinate
    ).get_instance_id()

    var distant := config.chunk_to_center(Vector2i(5, 0))

    # Returning player demand resets retention.
    player.position = distant

    manager.update(parent, 0.0)
    manager.update(parent, 2.0)

    player.position = Vector3.ZERO

    var report := manager.update(parent, 1.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Returning player prevents deactivation"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Returning player consumes no release budget"
    )

    player.position = distant

    manager.update(parent, 0.0)
    manager.update(parent, 2.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Player return resets retention timer"
    )

    # Drone demand independently protects the region.
    drone.enabled = true
    drone.position = Vector3.ZERO

    report = manager.update(parent, 10.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Drone independently protects region"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Drone protection consumes no release budget"
    )

    drone.enabled = false

    manager.update(parent, 0.0)
    manager.update(parent, 2.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Drone demand resets retention timer"
    )

    # Mission protection interrupts retention.
    check(
        record.pin(&"mission"),
        "Acquire mission protection"
    )

    report = manager.update(parent, 30.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Mission pin preserves active region"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Mission pin consumes no release budget"
    )

    check(
        record.unpin(&"mission"),
        "Release mission protection"
    )

    manager.update(parent, 0.0)
    manager.update(parent, 2.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Mission protection resets retention timer"
    )

    # Losing all observers must suspend unloading.
    player.enabled = false

    report = manager.update(parent, 60.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Observer loss preserves active region"
    )

    check(
        report["deactivation_attempts"] == 0,
        "Observer loss prevents deactivation attempts"
    )

    check(
        report["unload_attempts"] == 0,
        "Observer loss prevents unloading attempts"
    )

    player.enabled = true

    manager.update(parent, 0.0)
    manager.update(parent, 2.0)

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Observer recovery starts fresh retention"
    )

    report = manager.update(parent, 1.0)

    check(
        coordinate in report["deactivated"],
        "Region deactivates after fresh retention"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Region remains physically loaded"
    )

    # Returning demand must reactivate the same instance.
    manager.update(parent, 2.0)

    drone.enabled = true
    drone.position = Vector3.ZERO

    report = manager.update(parent, 1.0)

    check(
        coordinate in report["activated"],
        "Returning drone reactivates detached region"
    )

    check(
        report["unload_attempts"] == 0,
        "Reactivation prevents unloading"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Reactivated region reaches active state"
    )

    check(
        loader.get_instance_count() == 1,
        "Reactivation creates no duplicate instance"
    )

    check(
        loader.get_instance(coordinate).get_instance_id()
        == original_id,
        "Reactivation preserves physical instance identity"
    )

    check(
        parent.get_child_count() == 1,
        "Reactivated region attached exactly once"
    )

    check(
        registry.get_chunk_count() == 1,
        "Interruptions preserve logical registry"
    )

    check(
        not manager.is_updating(),
        "Interruptions preserve manager availability"
    )

    parent.free()


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
