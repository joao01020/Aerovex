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

var nested_attempted: bool = false
var nested_result: bool = false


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

    var coordinate := Vector2i(2, -3)
    var record := ChunkRecord.new(coordinate)

    check(
        loader.load_chunk(record, scene, config),
        "Chunk loading succeeds"
    )

    var instance := loader.get_instance(coordinate)

    if not is_instance_valid(instance):
        check(false, "Loaded instance exists")
        parent.free()
        finish()
        return

    var callback := func() -> void:
        nested_attempted = true

        nested_result = record.transition_to(
            ChunkState.State.UNLOADING
        )

    instance.tree_entered.connect(callback)

    check(
        loader.activate_chunk(record, parent),
        "Original activation succeeds"
    )

    check(
        nested_attempted,
        "Nested state transition attempted"
    )

    check(
        not nested_result,
        "Conflicting state transition rejected"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Original record reaches active state"
    )

    check(
        instance.get_parent() == parent,
        "Instance remains attached"
    )

    check(
        instance.is_inside_tree(),
        "Instance remains inside scene tree"
    )

    check(
        loader.get_instance(coordinate) == instance,
        "Instance identity preserved"
    )

    check(
        loader.get_instance_count() == 1,
        "One instance remains registered"
    )

    check(
        parent.get_child_count() == 1,
        "One physical chunk remains active"
    )

    instance.tree_entered.disconnect(callback)

    if is_instance_valid(instance):
        if instance.get_parent() == null:
            instance.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderActivationReentrancy] Passed: ",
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
