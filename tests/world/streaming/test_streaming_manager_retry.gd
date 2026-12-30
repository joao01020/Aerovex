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

    var a := Vector2i.ZERO
    var b := Vector2i(2, 0)

    var record_a := registry.register_chunk(a)
    var record_b := registry.register_chunk(b)

    check(
        record_a.pin(&"mission_a"),
        "First region pinned"
    )

    check(
        record_b.pin(&"mission_b"),
        "Second region pinned"
    )

    var invalid_scene := create_scene(Node.new())
    var valid_scene := create_scene(Node3D.new())

    check(
        catalog.register_scene(a, invalid_scene),
        "Invalid root scene registered"
    )

    check(
        catalog.register_scene(b, valid_scene),
        "Valid scene registered"
    )

    # Update 1: the first region fails.
    var first := manager.update(parent)

    check(first["accepted"], "First update accepted")

    check(
        first["load_attempts"] == 1,
        "First update respects budget"
    )

    check(
        first["load_failed"].has(a),
        "Invalid region fails"
    )

    check(
        first["deferred_loads"].has(b),
        "Valid region initially deferred"
    )

    check(
        record_a.get_state() == ChunkState.State.UNLOADED,
        "Failed region returns to unloaded"
    )

    # Update 2: the failed region should wait.
    var second := manager.update(parent)

    check(
        second["accepted"],
        "Second update accepted"
    )

    check(
        second["load_attempts"] == 1,
        "Second update respects budget"
    )

    check(
        not second["load_failed"].has(a),
        "Failed region respects cooldown"
    )

    check(
        second["loaded"].has(b),
        "Valid region receives loading budget"
    )

    check(
        record_b.get_state() == ChunkState.State.LOADED,
        "Valid region reaches loaded state"
    )

    # Update 3: retry A and activate B.
    var third := manager.update(parent)

    check(
        third["load_failed"].has(a),
        "Failed region retried after cooldown"
    )

    check(
        third["activated"].has(b),
        "Valid region activated independently"
    )

    check(
        record_b.get_state() == ChunkState.State.ACTIVE,
        "Valid region reaches active state"
    )

    # Update 4: replace the defective scene.
    check(
        catalog.unregister_scene(a),
        "Defective scene removed"
    )

    check(
        catalog.register_scene(a, valid_scene),
        "Replacement scene registered"
    )

    var fourth := manager.update(parent)

    check(
        fourth["load_attempts"] == 0,
        "Second cooldown starts"
    )

    # Update 5: cooldown continues.
    var fifth := manager.update(parent)

    check(
        fifth["load_attempts"] == 0,
        "Second cooldown continues"
    )

    # Update 6: replacement can now load.
    var sixth := manager.update(parent)

    check(
        sixth["loaded"].has(a),
        "Replacement scene loaded after cooldown"
    )

    check(
        record_a.get_state() == ChunkState.State.LOADED,
        "Recovered region reaches loaded state"
    )

    # Update 7: activate recovered region.
    var seventh := manager.update(parent)

    check(
        seventh["activated"].has(a),
        "Recovered region activated"
    )

    check(
        record_a.get_state() == ChunkState.State.ACTIVE,
        "Recovered region reaches active state"
    )

    check(
        record_b.get_state() == ChunkState.State.ACTIVE,
        "Independent region remains active"
    )

    check(
        loader.get_instance_count() == 2,
        "Exactly two instances loaded"
    )

    check(
        parent.get_child_count() == 2,
        "No duplicate physical instances"
    )

    check(
        record_a.get_pin_count() == 1,
        "First mission pin preserved"
    )

    check(
        record_b.get_pin_count() == 1,
        "Second mission pin preserved"
    )

    parent.free()

    print(
        "[StreamingManagerRetry] Passed: ",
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
