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

    var replacement_parent := Node3D.new()
    root.add_child(replacement_parent)

    var source := Node3D.new()
    var scene := PackedScene.new()

    check(
        scene.pack(source) == OK,
        "Scene packed"
    )

    source.free()

    var coordinate := Vector2i(2, -1)
    var record := ChunkRecord.new(coordinate)

    check(
        loader.load_chunk(record, scene, config),
        "Region loaded"
    )

    check(
        loader.activate_chunk(record, parent),
        "Region activated"
    )

    var instance := loader.get_instance(coordinate)

    check(
        is_instance_valid(instance),
        "Original instance valid"
    )

    if not is_instance_valid(instance):
        parent.free()
        replacement_parent.free()
        quit(1)
        return

    var original_id := instance.get_instance_id()

    var results := {
        "calls": 0,
        "pin_accepted": false
    }

    var callback := func():
        results["calls"] += 1

        results["pin_accepted"] = (
            record.pin(&"late_mission")
        )

        parent.queue_free()

    instance.tree_exiting.connect(
        callback,
        CONNECT_ONE_SHOT
    )

    loader.deactivate_chunk(record)

    check(
        results["calls"] == 1,
        "Transition callback executed once"
    )

    check(
        results["pin_accepted"],
        "Late mission pin accepted"
    )

    check(
        parent.is_queued_for_deletion(),
        "Original parent invalidated"
    )

    check(
        record.is_pinned(),
        "Mission protection preserved"
    )

    check(
        record.get_pin_count() == 1,
        "Exactly one mission pin preserved"
    )

    check(
        is_instance_valid(instance),
        "Physical instance preserved"
    )

    check(
        instance.get_parent() == null,
        "Physical instance detached"
    )

    check(
        not instance.is_inside_tree(),
        "Detached instance outside tree"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Logical state reflects detached instance"
    )

    check(
        loader.get_instance_count() == 1,
        "Loader retains exactly one instance"
    )

    check(
        not loader.unload_chunk(record),
        "Mission pin prevents physical destruction"
    )

    var token := record.acquire_transition_lock()

    check(
        token != null,
        "Transition lock released"
    )

    if token != null:
        check(
            record.release_transition_lock(token),
            "Transition lock remains usable"
        )

    check(
        loader.activate_chunk(record, replacement_parent),
        "Region reactivated under replacement parent"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Recovered region reaches active state"
    )

    check(
        instance.get_parent() == replacement_parent,
        "Recovered instance attached correctly"
    )

    check(
        instance.is_inside_tree(),
        "Recovered instance inside tree"
    )

    check(
        instance.get_instance_id() == original_id,
        "Original physical identity preserved"
    )

    check(
        replacement_parent.get_child_count() == 1,
        "No duplicate active children"
    )

    check(
        record.is_pinned(),
        "Mission protection survives reactivation"
    )

    check(
        loader.get_instance_count() == 1,
        "No duplicate physical instances"
    )

    check(
        record.unpin(&"late_mission"),
        "Mission protection released"
    )

    replacement_parent.free()

    await process_frame

    print(
        "[ChunkLoaderTransitionRecovery] Passed: ",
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
