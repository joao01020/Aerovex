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

var recovery_signals: int = 0
var previous_state: int = -1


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
        record.pin(&"mission"),
        "Mission pin acquired"
    )

    check(
        record.pin(&"surveillance"),
        "Surveillance pin acquired"
    )

    check(
        record.get_pin_count() == 2,
        "Two independent pins registered"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Pinned chunk loading succeeds"
    )

    check(
        loader.activate_chunk(record, parent),
        "Pinned chunk activation succeeds"
    )

    var instance := loader.get_instance(coordinate)

    if not is_instance_valid(instance):
        check(false, "Initial instance exists")
        parent.free()
        finish()
        return

    var callback := func(
        _coordinate: Vector2i,
        previous: int,
        current: int
    ) -> void:
        if current == ChunkState.State.UNLOADED:
            recovery_signals += 1
            previous_state = previous

    record.state_changed.connect(callback)

    instance.free()

    check(
        not loader.has_instance(coordinate),
        "Destroyed pinned instance unavailable"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Pinned record recovers to unloaded"
    )

    check(
        record.is_pinned(),
        "Record remains pinned after recovery"
    )

    check(
        record.get_pin_count() == 2,
        "Both pins preserved after recovery"
    )

    check(
        loader.get_instance_count() == 0,
        "Destroyed instance removed from count"
    )

    check(
        recovery_signals == 1,
        "Exactly one recovery signal emitted"
    )

    check(
        previous_state == ChunkState.State.ACTIVE,
        "Recovery signal preserves previous state"
    )

    check(
        not loader.has_instance(coordinate),
        "Repeated missing instance query is safe"
    )

    check(
        recovery_signals == 1,
        "Repeated query emits no duplicate recovery"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Pinned chunk can reload"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Recovered chunk reaches loaded state"
    )

    check(
        record.get_pin_count() == 2,
        "Both pins preserved after reloading"
    )

    check(
        not record.transition_to(
            ChunkState.State.UNLOADING
        ),
        "Normal unloading remains blocked by pins"
    )

    check(
        loader.activate_chunk(record, parent),
        "Recovered chunk can activate"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Recovered chunk reaches active state"
    )

    check(
        parent.get_child_count() == 1,
        "One physical chunk reconstructed"
    )

    check(
        record.unpin(&"mission"),
        "Original mission pin can be released"
    )

    check(
        record.is_pinned(),
        "Surveillance pin remains active"
    )

    check(
        record.get_pin_count() == 1,
        "One independent pin remains"
    )

    check(
        record.unpin(&"surveillance"),
        "Original surveillance pin can be released"
    )

    check(
        not record.is_pinned(),
        "All pins successfully released"
    )

    record.state_changed.disconnect(callback)

    var recovered := loader.get_instance(coordinate)

    if is_instance_valid(recovered):
        if recovered.get_parent() == null:
            recovered.free()

    parent.free()

    finish()


func finish() -> void:
    print(
        "[ChunkLoaderPinnedRecovery] Passed: ",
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
