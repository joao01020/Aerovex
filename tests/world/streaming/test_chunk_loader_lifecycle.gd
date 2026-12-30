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

    var loaded := ChunkRecord.new(Vector2i(2, -3))
    var active := ChunkRecord.new(Vector2i(4, 5))

    check(
        loader.load_chunk(loaded, scene, config),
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

    check(
        loader.get_instance_count() == 2,
        "Two instances initially registered"
    )

    var loaded_instance := loader.get_instance(
        loaded.get_coordinate()
    )

    var active_instance := loader.get_instance(
        active.get_coordinate()
    )

    if (
        not is_instance_valid(loaded_instance)
        or not is_instance_valid(active_instance)
    ):
        check(false, "Initial instances exist")

        if is_instance_valid(loaded_instance):
            loaded_instance.free()

        if is_instance_valid(active_instance):
            active_instance.free()

        parent.free()
        finish()
        return

    loaded_instance.free()

    check(
        not loader.has_instance(loaded.get_coordinate()),
        "Destroyed detached instance is unavailable"
    )

    check(
        loader.get_instance_count() == 1,
        "Destroyed detached instance removed from count"
    )

    check(
        loaded.get_state() == ChunkState.State.UNLOADED,
        "Destroyed detached chunk returns to unloaded"
    )

    check(
        loader.has_instance(active.get_coordinate()),
        "Independent active instance preserved"
    )

    check(
        active.get_state() == ChunkState.State.ACTIVE,
        "Independent active state preserved"
    )

    active_instance.free()

    check(
        not loader.has_instance(active.get_coordinate()),
        "Destroyed active instance is unavailable"
    )

    check(
        loader.get_instance_count() == 0,
        "All destroyed instances removed from count"
    )

    check(
        active.get_state() == ChunkState.State.UNLOADED,
        "Destroyed active chunk returns to unloaded"
    )

    check(
        parent.get_child_count() == 0,
        "No physical chunks remain attached"
    )

    check(
        loader.load_chunk(loaded, scene, config),
        "Destroyed detached chunk can reload"
    )

    check(
        loader.load_chunk(active, scene, config),
        "Destroyed active chunk can reload"
    )

    check(
        loader.get_instance_count() == 2,
        "Both reloaded instances registered"
    )

    for record in [loaded, active]:
        var instance := loader.get_instance(
            record.get_coordinate()
        )

        if is_instance_valid(instance):
            instance.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderLifecycle] Passed: ",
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
