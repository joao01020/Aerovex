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
var nested_instance: Node3D = null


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

    original.state_changed.connect(
        func(
            _coordinate: Vector2i,
            _previous: int,
            current: int
        ) -> void:
            if current != ChunkState.State.LOADING:
                return

            nested_attempted = true

            nested_result = loader.load_chunk(
                duplicate,
                scene,
                config
            )

            if nested_result:
                nested_instance = loader.get_instance(
                    coordinate
                )
    )

    check(
        loader.load_chunk(original, scene, config),
        "Original loading succeeds"
    )

    check(
        nested_attempted,
        "Nested loading attempted"
    )

    check(
        not nested_result,
        "Nested loading rejected"
    )

    check(
        duplicate.get_state() == ChunkState.State.UNLOADED,
        "Duplicate record remains unloaded"
    )

    check(
        original.get_state() == ChunkState.State.LOADED,
        "Original record reaches loaded state"
    )

    check(
        loader.get_instance_count() == 1,
        "Only one instance registered"
    )

    var instance := loader.get_instance(coordinate)

    check(
        is_instance_valid(instance),
        "Original instance exists"
    )

    check(
        not is_instance_valid(nested_instance),
        "No secondary physical instance created"
    )

    check(
        loader.activate_chunk(original, parent),
        "Original instance can activate"
    )

    check(
        original.get_state() == ChunkState.State.ACTIVE,
        "Original record reaches active state"
    )

    check(
        parent.get_child_count() == 1,
        "Only one active physical chunk"
    )

    if is_instance_valid(nested_instance):
        if nested_instance != instance:
            nested_instance.free()

    if is_instance_valid(instance):
        if instance.get_parent() == null:
            instance.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderReentrancy] Passed: ",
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
