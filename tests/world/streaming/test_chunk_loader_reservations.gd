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

var independent_attempted: bool = false
var independent_result: bool = false

var activation_attempted: bool = false
var activation_result: bool = false


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var loader := ChunkLoader.new()

    var parent := Node3D.new()
    root.add_child(parent)

    var scene := create_scene(true)
    var invalid_scene := create_scene(false)

    var original := ChunkRecord.new(Vector2i(2, -3))
    var independent := ChunkRecord.new(Vector2i(4, 5))
    var retry := ChunkRecord.new(Vector2i(-2, 1))

    var callback := func(
        _coordinate: Vector2i,
        _previous: int,
        current: int
    ) -> void:
        if current == ChunkState.State.LOADING:
            independent_attempted = true

            independent_result = loader.load_chunk(
                independent,
                scene,
                config
            )

        if current == ChunkState.State.LOADED:
            activation_attempted = true

            activation_result = loader.activate_chunk(
                original,
                parent
            )

    original.state_changed.connect(callback)

    check(
        loader.load_chunk(original, scene, config),
        "Original loading succeeds"
    )

    original.state_changed.disconnect(callback)

    check(
        independent_attempted,
        "Independent loading attempted"
    )

    check(
        independent_result,
        "Independent loading permitted"
    )

    check(
        independent.get_state() == ChunkState.State.LOADED,
        "Independent record reaches loaded state"
    )

    check(
        original.get_state() == ChunkState.State.LOADED,
        "Original record reaches loaded state"
    )

    check(
        loader.get_instance_count() == 2,
        "Two independent instances registered"
    )

    check(
        activation_attempted,
        "Premature activation attempted"
    )

    check(
        not activation_result,
        "Premature activation rejected"
    )

    check(
        parent.get_child_count() == 0,
        "No premature physical attachment"
    )

    check(
        not loader.load_chunk(
            retry,
            invalid_scene,
            config
        ),
        "Invalid scene rejected"
    )

    check(
        retry.get_state() == ChunkState.State.UNLOADED,
        "Failed loading restores unloaded state"
    )

    check(
        not loader.has_instance(retry.get_coordinate()),
        "Failed loading leaves no instance"
    )

    check(
        loader.get_instance_count() == 2,
        "Failed loading preserves existing instances"
    )

    check(
        loader.load_chunk(retry, scene, config),
        "Retry succeeds after failed loading"
    )

    check(
        retry.get_state() == ChunkState.State.LOADED,
        "Retry reaches loaded state"
    )

    check(
        loader.get_instance_count() == 3,
        "Three instances registered"
    )

    check(
        loader.activate_chunk(original, parent),
        "Original activation succeeds after loading"
    )

    check(
        loader.activate_chunk(independent, parent),
        "Independent activation succeeds"
    )

    check(
        loader.activate_chunk(retry, parent),
        "Retried chunk activation succeeds"
    )

    check(
        parent.get_child_count() == 3,
        "Three physical chunks attached"
    )

    for record in [original, independent, retry]:
        var instance := loader.get_instance(
            record.get_coordinate()
        )

        if is_instance_valid(instance):
            if instance.get_parent() == null:
                instance.free()

    parent.free()

    finish()


func create_scene(is_3d: bool) -> PackedScene:
    var scene_root: Node

    if is_3d:
        scene_root = Node3D.new()
    else:
        scene_root = Node.new()

    var scene := PackedScene.new()
    var result := scene.pack(scene_root)

    scene_root.free()

    assert(result == OK)

    return scene


func finish() -> void:
    print(
        "[ChunkLoaderReservations] Passed: ",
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
