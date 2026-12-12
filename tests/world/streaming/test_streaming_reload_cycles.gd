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

const CYCLE_COUNT: int = 10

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

    var parent := Node3D.new()
    root.add_child(parent)

    var template := Node3D.new()

    var marker := Node3D.new()
    marker.name = "PersistentSceneMarker"
    marker.position = Vector3(2.0, 3.0, 4.0)

    template.add_child(marker)
    marker.owner = template

    var scene := PackedScene.new()

    check(
        scene.pack(template) == OK,
        "Pack reusable region scene"
    )

    template.free()

    var coordinate := Vector2i(2, -3)
    var center := config.chunk_to_center(coordinate)

    var record := registry.register_chunk(coordinate)

    check(
        catalog.register_scene(coordinate, scene),
        "Register reusable region scene"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = center

    check(
        observers.register_observer(player),
        "Register player observer"
    )

    var distant := config.chunk_to_center(
        coordinate + Vector2i(5, 0)
    )

    var previous_id: int = 0
    var instance_ids: Dictionary = {}

    for cycle in range(CYCLE_COUNT):
        print(
            "[ReloadCycle] Starting cycle ",
            cycle + 1,
            "/",
            CYCLE_COUNT
        )

        player.position = center

        var report := manager.update(parent, 0.0)

        check(
            report["accepted"],
            "Reload update accepted"
        )

        check(
            coordinate in report["loaded"],
            "Region physically reconstructed"
        )

        check(
            report["load_attempts"] == 1,
            "Exactly one load attempt"
        )

        check(
            record.get_state() == ChunkState.State.LOADED,
            "Reconstructed region reaches loaded state"
        )

        var instance := loader.get_instance(coordinate)

        check(
            is_instance_valid(instance),
            "Reconstructed instance is valid"
        )

        if not is_instance_valid(instance):
            break

        var current_id := instance.get_instance_id()

        check(
            current_id != previous_id,
            "Reload creates a new physical identity"
        )

        check(
            not instance_ids.has(current_id),
            "Physical identity has not been reused"
        )

        instance_ids[current_id] = true
        previous_id = current_id

        var instance_reference: WeakRef = weakref(instance)

        check(
            instance.position.is_equal_approx(center),
            "Region position preserved"
        )

        check(
            instance.get_meta("chunk_coordinate") == coordinate,
            "Region coordinate metadata preserved"
        )

        check(
            instance.get_parent() == null,
            "Loaded instance remains detached"
        )

        check(
            loader.get_instance_count() == 1,
            "Exactly one physical instance exists"
        )

        var restored_marker := instance.get_node_or_null(
            "PersistentSceneMarker"
        ) as Node3D

        check(
            is_instance_valid(restored_marker),
            "Scene hierarchy reconstructed"
        )

        if is_instance_valid(restored_marker):
            check(
                restored_marker.position.is_equal_approx(
                    Vector3(2.0, 3.0, 4.0)
                ),
                "Scene child transform preserved"
            )

        report = manager.update(parent, 0.0)

        check(
            coordinate in report["activated"],
            "Reconstructed region activated"
        )

        check(
            record.get_state() == ChunkState.State.ACTIVE,
            "Reconstructed region reaches active state"
        )

        check(
            instance.get_parent() == parent,
            "Instance attached to correct parent"
        )

        check(
            parent.get_child_count() == 1,
            "No duplicate active instances"
        )

        check(
            registry.get_chunk(coordinate) == record,
            "Logical record identity preserved"
        )

        player.position = distant

        manager.update(parent, 0.0)

        report = manager.update(parent, 3.0)

        check(
            coordinate in report["deactivated"],
            "Region automatically deactivated"
        )

        check(
            record.get_state() == ChunkState.State.LOADED,
            "Deactivated region remains loaded"
        )

        check(
            parent.get_child_count() == 0,
            "Region removed from active hierarchy"
        )

        check(
            is_instance_valid(instance),
            "Deactivation preserves physical instance"
        )

        report = manager.update(parent, 3.0)

        check(
            coordinate in report["unloaded"],
            "Region automatically unloaded"
        )

        check(
            record.get_state() == ChunkState.State.UNLOADED,
            "Region returns to unloaded state"
        )

        check(
            instance_reference.get_ref() == null,
            "Previous physical instance destroyed"
        )

        check(
            not loader.has_instance(coordinate),
            "Loader contains no stale instance"
        )

        check(
            loader.get_instance_count() == 0,
            "No physical instances remain"
        )

        check(
            registry.get_chunk(coordinate) == record,
            "Unloading preserves logical identity"
        )

        check(
            registry.get_chunk_count() == 1,
            "Registry does not accumulate duplicates"
        )

        check(
            catalog.get_scene(coordinate) == scene,
            "Reusable scene resource preserved"
        )

        check(
            catalog.get_scene_count() == 1,
            "Catalog does not accumulate duplicates"
        )

        check(
            not manager.is_updating(),
            "Manager releases update lock"
        )

    check(
        instance_ids.size() == CYCLE_COUNT,
        "All reload cycles completed"
    )

    check(
        parent.get_child_count() == 0,
        "Final active hierarchy is empty"
    )

    check(
        loader.get_instance_count() == 0,
        "Final physical instance count is zero"
    )

    check(
        registry.get_chunk_count() == 1,
        "Final logical registry remains intact"
    )

    parent.free()

    print(
        "[StreamingReloadCycles] Passed: ",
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
