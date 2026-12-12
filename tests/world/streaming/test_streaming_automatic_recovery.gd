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
    test_external_destruction(false, false)
    test_external_destruction(true, false)
    test_external_destruction(true, true)

    print(
        "[StreamingAutomaticRecovery] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func test_external_destruction(
    activate_before_destruction: bool,
    protect_with_pin: bool
) -> void:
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

    check(
        scene.pack(template) == OK,
        "Pack recovery scene"
    )

    template.free()

    var coordinate := Vector2i(3, -2)
    var center := config.chunk_to_center(coordinate)

    var record := registry.register_chunk(coordinate)

    check(
        catalog.register_scene(coordinate, scene),
        "Register recovery scene"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = center

    check(
        observers.register_observer(player),
        "Register recovery observer"
    )

    manager.update(parent, 0.0)

    if activate_before_destruction:
        manager.update(parent, 0.0)

    var expected_state: int = (
        ChunkState.State.ACTIVE
        if activate_before_destruction
        else ChunkState.State.LOADED
    )

    check(
        record.get_state() == expected_state,
        "Region reaches expected initial state"
    )

    if protect_with_pin:
        check(
            record.pin(&"mission"),
            "Acquire mission protection"
        )

        player.position = config.chunk_to_center(
            coordinate + Vector2i(5, 0)
        )

    var original := loader.get_instance(coordinate)

    check(
        is_instance_valid(original),
        "Original instance exists"
    )

    if not is_instance_valid(original):
        parent.free()
        return

    var original_id := original.get_instance_id()
    var original_reference: WeakRef = weakref(original)

    # Simulate destruction outside the streaming lifecycle.
    original.free()

    check(
        original_reference.get_ref() == null,
        "External destruction completed"
    )

    check(
        parent.get_child_count() == 0,
        "No original active children remain"
    )

    # Recovery must happen through the public manager API.
    var report := manager.update(parent, 0.0)

    check(
        report["accepted"],
        "Recovery update accepted"
    )

    check(
        coordinate in report["loaded"],
        "Missing physical instance reconstructed"
    )

    check(
        report["load_attempts"] == 1,
        "Recovery performs exactly one load attempt"
    )

    check(
        report["load_failed"].is_empty(),
        "Recovery has no load failures"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Recovered region reaches loaded state"
    )

    var recovered := loader.get_instance(coordinate)

    check(
        is_instance_valid(recovered),
        "Recovered physical instance is valid"
    )

    if not is_instance_valid(recovered):
        parent.free()
        return

    check(
        recovered.get_instance_id() != original_id,
        "Recovery creates new physical identity"
    )

    check(
        recovered.position.is_equal_approx(center),
        "Recovered position preserved"
    )

    check(
        recovered.get_meta("chunk_coordinate") == coordinate,
        "Recovered coordinate metadata preserved"
    )

    check(
        registry.get_chunk(coordinate) == record,
        "Recovery preserves logical identity"
    )

    check(
        loader.get_instance_count() == 1,
        "Recovery creates no duplicate instances"
    )

    check(
        catalog.get_scene(coordinate) == scene,
        "Recovery preserves scene resource"
    )

    report = manager.update(parent, 0.0)

    check(
        coordinate in report["activated"],
        "Recovered region activated"
    )

    check(
        report["activation_attempts"] == 1,
        "Recovery performs exactly one activation"
    )

    check(
        report["activation_failed"].is_empty(),
        "Recovery has no activation failures"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Recovered region reaches active state"
    )

    check(
        recovered.get_parent() == parent,
        "Recovered instance attached correctly"
    )

    check(
        parent.get_child_count() == 1,
        "Exactly one active child exists"
    )

    if protect_with_pin:
        check(
            record.is_pinned(),
            "Mission protection survives recovery"
        )

        check(
            record.get_pin_count() == 1,
            "Mission protection count preserved"
        )

        report = manager.update(parent, 60.0)

        check(
            record.get_state() == ChunkState.State.ACTIVE,
            "Recovered mission region remains protected"
        )

        check(
            report["deactivation_attempts"] == 0,
            "Protected region is not deactivated"
        )

        check(
            report["unload_attempts"] == 0,
            "Protected region is not unloaded"
        )

        check(
            record.unpin(&"mission"),
            "Release recovered mission protection"
        )

    check(
        registry.get_chunk_count() == 1,
        "Recovery preserves registry size"
    )

    check(
        catalog.get_scene_count() == 1,
        "Recovery preserves catalog size"
    )

    check(
        not manager.is_updating(),
        "Recovery releases manager update lock"
    )

    parent.free()


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
