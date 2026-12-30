extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var loader := ChunkLoader.new()

    var parent := Node3D.new()
    root.add_child(parent)

    var scene_root := Node3D.new()
    var scene := PackedScene.new()
    var pack_result := scene.pack(scene_root)

    scene_root.free()

    if pack_result != OK:
        check(false, "Test scene packing")
        parent.free()
        finish()
        return

    var detached := ChunkRecord.new(Vector2i(2, -3))
    var active := ChunkRecord.new(Vector2i(4, 5))

    check(
        loader.load_chunk(detached, scene, config),
        "Detached chunk loading succeeds"
    )

    check(
        loader.load_chunk(active, scene, config),
        "Second chunk loading succeeds"
    )

    check(
        loader.activate_chunk(active, parent),
        "Second chunk activation succeeds"
    )

    var detached_instance := loader.get_instance(
        detached.get_coordinate()
    )

    var active_instance := loader.get_instance(
        active.get_coordinate()
    )

    if (
        not is_instance_valid(detached_instance)
        or not is_instance_valid(active_instance)
    ):
        check(false, "Initial instances exist")

        if is_instance_valid(detached_instance):
            detached_instance.free()

        if is_instance_valid(active_instance):
            active_instance.free()

        parent.free()
        finish()
        return

    check(
        detached_instance.get_parent() == null,
        "Detached instance has no parent"
    )

    check(
        active_instance.get_parent() == parent,
        "Active instance belongs to world parent"
    )

    check(
        detached.pin(&"mission"),
        "Detached chunk receives mission pin"
    )

    var loader_reference: WeakRef = weakref(loader)

    loader = null

    check(
        loader_reference.get_ref() == null,
        "ChunkLoader successfully destroyed"
    )

    check(
        not is_instance_valid(detached_instance),
        "Detached instance automatically released"
    )

    check(
        detached.get_state() == ChunkState.State.UNLOADED,
        "Detached record returns to unloaded"
    )

    check(
        detached.is_pinned(),
        "Detached mission pin preserved"
    )

    check(
        detached.get_pin_count() == 1,
        "Detached pin count preserved"
    )

    check(
        is_instance_valid(active_instance),
        "Active world instance preserved"
    )

    check(
        active.get_state() == ChunkState.State.ACTIVE,
        "Active record state preserved"
    )

    check(
        parent.get_child_count() == 1,
        "World retains one active chunk"
    )

    if is_instance_valid(active_instance):
        check(
            active_instance.get_parent() == parent,
            "Active instance retains world ownership"
        )
    else:
        check(false, "Active instance retains world ownership")

    check(
        detached.unpin(&"mission"),
        "Original mission pin can be released"
    )

    if is_instance_valid(detached_instance):
        detached_instance.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderDisposal] Passed: ",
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
