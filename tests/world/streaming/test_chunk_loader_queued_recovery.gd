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
    await test_queued_destruction(false)
    await test_queued_destruction(true)

    print(
        "[ChunkLoaderQueuedRecovery] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func test_queued_destruction(protect_with_pin: bool) -> void:
    print(
        "[QueuedRecovery] Mission protection: ",
        protect_with_pin
    )

    var config := ChunkConfig.new()
    var loader := ChunkLoader.new()

    var parent := Node3D.new()
    root.add_child(parent)

    var source := Node3D.new()
    var scene := PackedScene.new()

    check(
        scene.pack(source) == OK,
        "Scene packed"
    )

    source.free()

    var coordinate := Vector2i(3, -1)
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
        return

    var original_id := instance.get_instance_id()
    var reference: WeakRef = weakref(instance)

    var results := {
        "calls": 0,
        "pin_accepted": false
    }

    var callback := func():
        results["calls"] += 1

        if protect_with_pin:
            results["pin_accepted"] = (
                record.pin(&"mission")
            )

        instance.queue_free()

    instance.tree_exiting.connect(
        callback,
        CONNECT_ONE_SHOT
    )

    loader.deactivate_chunk(record)

    check(
        results["calls"] == 1,
        "Destruction callback executed once"
    )

    check(
        is_instance_valid(instance),
        "Queued instance still physically exists"
    )

    check(
        instance.is_queued_for_deletion(),
        "Instance queued for deletion"
    )

    check(
        instance.get_parent() == null,
        "Queued instance remains detached"
    )

    check(
        loader.get_instance(coordinate) == null,
        "Queued instance unavailable for lookup"
    )

    check(
        not loader.has_instance(coordinate),
        "Queued instance not considered available"
    )

    check(
        loader.get_instance_count() == 0,
        "Queued instance excluded from available count"
    )

    check(
        not loader.activate_chunk(record, parent),
        "Queued instance cannot be reactivated"
    )

    check(
        parent.get_child_count() == 0,
        "No queued children restored"
    )

    if protect_with_pin:
        check(
            results["pin_accepted"],
            "Late mission pin accepted"
        )

        check(
            record.is_pinned(),
            "Mission protection preserved"
        )

    # Allow queued destruction to complete.
    await process_frame
    await process_frame

    check(
        reference.get_ref() == null,
        "Queued physical instance destroyed"
    )

    check(
        loader.get_instance_count() == 0,
        "No stale physical instances"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Logical state recovered after destruction"
    )

    check(
        record.is_pinned() == protect_with_pin,
        "Expected mission protection preserved"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Region reconstructed after destruction"
    )

    var replacement := loader.get_instance(coordinate)

    check(
        is_instance_valid(replacement),
        "Replacement instance valid"
    )

    if not is_instance_valid(replacement):
        parent.free()
        return

    check(
        replacement.get_instance_id() != original_id,
        "Replacement has new physical identity"
    )

    check(
        loader.activate_chunk(record, parent),
        "Replacement activated"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Recovered region active"
    )

    check(
        replacement.get_parent() == parent,
        "Replacement attached correctly"
    )

    check(
        parent.get_child_count() == 1,
        "Exactly one active child"
    )

    check(
        loader.get_instance_count() == 1,
        "Exactly one available instance"
    )

    if protect_with_pin:
        check(
            not loader.deactivate_chunk(record),
            "Mission protection blocks deactivation"
        )

        check(
            record.unpin(&"mission"),
            "Mission protection released"
        )

    check(
        loader.deactivate_chunk(record),
        "Recovered region deactivated"
    )

    check(
        loader.unload_chunk(record),
        "Recovered region unloaded"
    )

    check(
        loader.get_instance_count() == 0,
        "Final instance count is zero"
    )

    parent.free()


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
