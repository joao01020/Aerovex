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

    manager.max_loads_per_update = 1
    manager.max_activations_per_update = 1

    var parent := Node3D.new()
    root.add_child(parent)

    var coordinate := Vector2i(2, -1)

    var original := registry.register_chunk(coordinate)

    check(
        original.pin(&"original_mission"),
        "Original region pinned"
    )

    var invalid_scene := create_scene(Node.new())
    var valid_scene := create_scene(Node3D.new())

    check(
        catalog.register_scene(coordinate, invalid_scene),
        "Invalid scene registered"
    )

    # Update 1: initial failure.
    var first := manager.update(parent)

    check(
        first["load_failed"].has(coordinate),
        "Initial loading failure recorded"
    )

    # Update 2: initial cooldown.
    var second := manager.update(parent)

    check(
        second["retry_deferred_loads"].has(coordinate),
        "Initial cooldown respected"
    )

    # Update 3: second failure.
    var third := manager.update(parent)

    check(
        third["load_failed"].has(coordinate),
        "Second loading failure recorded"
    )

    check(
        original.get_state() == ChunkState.State.UNLOADED,
        "Failed region remains unloaded"
    )

    check(
        original.unpin(&"original_mission"),
        "Original mission pin released"
    )

    check(
        registry.unregister_chunk(coordinate),
        "Original region removed"
    )

    check(
        catalog.unregister_scene(coordinate),
        "Original scene removed"
    )

    check(
        not registry.has_chunk(coordinate),
        "Original coordinate absent from registry"
    )

    # Update 4: obsolete history should be removed.
    var fourth := manager.update(parent)

    check(
        fourth["accepted"],
        "Cleanup update accepted"
    )

    check(
        fourth["load_attempts"] == 0,
        "Removed region consumes no budget"
    )

    var replacement := registry.register_chunk(coordinate)

    check(
        replacement != original,
        "Replacement has independent record identity"
    )

    check(
        replacement.pin(&"replacement_mission"),
        "Replacement region pinned"
    )

    check(
        catalog.register_scene(coordinate, valid_scene),
        "Replacement scene registered"
    )

    # Update 5: new record must not inherit old cooldown.
    var fifth := manager.update(parent)

    check(
        not fifth["retry_deferred_loads"].has(coordinate),
        "Replacement does not inherit obsolete cooldown"
    )

    check(
        fifth["loaded"].has(coordinate),
        "Replacement loads immediately"
    )

    check(
        replacement.get_state() == ChunkState.State.LOADED,
        "Replacement reaches loaded state"
    )

    # Update 6: replacement activates.
    var sixth := manager.update(parent)

    check(
        sixth["activated"].has(coordinate),
        "Replacement activates"
    )

    check(
        replacement.get_state() == ChunkState.State.ACTIVE,
        "Replacement reaches active state"
    )

    check(
        original.get_state() == ChunkState.State.UNLOADED,
        "Original record remains unloaded"
    )

    check(
        original.get_pin_count() == 0,
        "Original record remains unpinned"
    )

    check(
        replacement.get_pin_count() == 1,
        "Replacement mission pin preserved"
    )

    check(
        loader.get_instance_count() == 1,
        "Exactly one replacement instance"
    )

    check(
        parent.get_child_count() == 1,
        "No duplicate attached nodes"
    )

    parent.free()

    print(
        "[StreamingRetryCleanup] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func create_scene(node: Node) -> PackedScene:
    var scene := PackedScene.new()
    var result := scene.pack(node)

    node.free()

    assert(result == OK)

    return scene


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
