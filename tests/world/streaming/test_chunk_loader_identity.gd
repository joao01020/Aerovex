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

    var coordinate := Vector2i(2, -3)

    var original := ChunkRecord.new(coordinate)
    var duplicate := ChunkRecord.new(coordinate)

    check(
        original != duplicate,
        "Records have distinct identities"
    )

    check(
        original.get_coordinate() == duplicate.get_coordinate(),
        "Records share the same coordinate"
    )

    check(
        loader.load_chunk(original, scene, config),
        "Original record loads chunk"
    )

    var instance := loader.get_instance(coordinate)

    if not is_instance_valid(instance):
        check(false, "Original instance exists")
        parent.free()
        finish()
        return

    check(
        duplicate.transition_to(ChunkState.State.LOADING),
        "Prepare duplicate record"
    )

    check(
        duplicate.transition_to(ChunkState.State.LOADED),
        "Duplicate reaches loaded state"
    )

    check(
        not loader.activate_chunk(duplicate, parent),
        "Foreign record activation rejected"
    )

    check(
        duplicate.get_state() == ChunkState.State.LOADED,
        "Foreign record state preserved"
    )

    check(
        original.get_state() == ChunkState.State.LOADED,
        "Original record state preserved"
    )

    check(
        instance.get_parent() == null,
        "Original instance remains detached"
    )

    check(
        loader.get_instance(coordinate) == instance,
        "Original instance identity preserved"
    )

    check(
        loader.get_instance_count() == 1,
        "No duplicate instance created"
    )

    check(
        loader.activate_chunk(original, parent),
        "Original record can activate its instance"
    )

    check(
        original.get_state() == ChunkState.State.ACTIVE,
        "Original record reaches active state"
    )

    check(
        instance.get_parent() == parent,
        "Original instance attached correctly"
    )

    check(
        parent.get_child_count() == 1,
        "Only one physical chunk exists"
    )

    if is_instance_valid(instance):
        if instance.get_parent() == null:
            instance.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderIdentity] Passed: ",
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
