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

    var source := Node3D.new()
    var scene := PackedScene.new()

    check(scene.pack(source) == OK, "Scene packed")
    source.free()

    var coordinate := Vector2i.ZERO
    var record := ChunkRecord.new(coordinate)

    check(
        loader.load_chunk(record, scene, config),
        "Chunk loaded"
    )

    check(
        loader.activate_chunk(record, parent),
        "Chunk activated"
    )

    var instance := loader.get_instance(coordinate)
    var instance_id := instance.get_instance_id()

    var results := {
        "calls": 0,
        "nested_deactivation": true,
        "nested_activation": true,
        "nested_loading": true,
        "state_mutation": true,
        "lock_acquired": true
    }

    var reentrant_callback := func():
        results["calls"] += 1

        results["nested_deactivation"] = (
            loader.deactivate_chunk(record)
        )

        results["nested_activation"] = (
            loader.activate_chunk(record, parent)
        )

        results["nested_loading"] = (
            loader.load_chunk(record, scene, config)
        )

        results["state_mutation"] = (
            record.transition_to(ChunkState.State.LOADED)
        )

        var nested_token := record.acquire_transition_lock()

        results["lock_acquired"] = nested_token != null

        if nested_token != null:
            record.release_transition_lock(nested_token)

    instance.tree_exiting.connect(
        reentrant_callback,
        CONNECT_ONE_SHOT
    )

    check(
        loader.deactivate_chunk(record),
        "Outer deactivation succeeds"
    )

    check(results["calls"] == 1, "Callback executed once")

    check(
        not results["nested_deactivation"],
        "Nested deactivation rejected"
    )

    check(
        not results["nested_activation"],
        "Nested activation rejected"
    )

    check(
        not results["nested_loading"],
        "Nested loading rejected"
    )

    check(
        not results["state_mutation"],
        "External state mutation rejected"
    )

    check(
        not results["lock_acquired"],
        "Nested transition lock rejected"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Final state consistent"
    )

    check(
        instance.get_parent() == null,
        "Instance detached"
    )

    check(
        loader.get_instance_count() == 1,
        "No duplicate instances"
    )

    check(
        loader.activate_chunk(record, parent),
        "Chunk reactivated after reentrant calls"
    )

    var pin_results := {
        "calls": 0,
        "accepted": false
    }

    var pin_callback := func():
        pin_results["calls"] += 1

        pin_results["accepted"] = (
            record.pin(&"late_mission")
        )

    instance.tree_exiting.connect(
        pin_callback,
        CONNECT_ONE_SHOT
    )

    check(
        not loader.deactivate_chunk(record),
        "Deactivation cancelled by late pin"
    )

    check(
        pin_results["calls"] == 1,
        "Pin callback executed once"
    )

    check(
        pin_results["accepted"],
        "Late mission pin accepted"
    )

    check(
        record.is_pinned(),
        "Mission protection preserved"
    )

    check(
        record.get_pin_count() == 1,
        "Exactly one mission pin"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Pinned region remains active"
    )

    check(
        instance.get_parent() == parent,
        "Instance restored to original parent"
    )

    check(
        instance.is_inside_tree(),
        "Restored instance inside tree"
    )

    check(
        loader.get_instance(coordinate).get_instance_id()
        == instance_id,
        "Original instance identity preserved"
    )

    check(
        parent.get_child_count() == 1,
        "No duplicate restored children"
    )

    check(
        loader.get_instance_count() == 1,
        "Loader instance count preserved"
    )

    check(
        not loader.deactivate_chunk(record),
        "Subsequent deactivation remains blocked"
    )

    check(
        record.unpin(&"late_mission"),
        "Late mission pin released"
    )

    check(
        loader.deactivate_chunk(record),
        "Deactivation succeeds after pin release"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Final loaded state"
    )

    check(
        instance.get_parent() == null,
        "Final instance detached"
    )

    var final_token := record.acquire_transition_lock()

    check(
        final_token != null,
        "Transition lock released correctly"
    )

    if final_token != null:
        check(
            record.release_transition_lock(final_token),
            "Final transition lock released"
        )

    check(
        loader.activate_chunk(record, parent),
        "Final reactivation succeeds"
    )

    parent.free()

    check(
        loader.get_instance_count() == 0,
        "Destroyed instance recovered"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Record recovered after cleanup"
    )

    print(
        "[ChunkLoaderDeactivationReentrancy] Passed: ",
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
