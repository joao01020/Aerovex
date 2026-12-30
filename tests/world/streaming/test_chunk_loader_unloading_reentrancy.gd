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

    var coordinate := Vector2i(1, -2)
    var record := ChunkRecord.new(coordinate)
    var foreign := ChunkRecord.new(coordinate)

    check(
        loader.load_chunk(record, scene, config),
        "Chunk loaded"
    )

    var instance := loader.get_instance(coordinate)
    var original_id := instance.get_instance_id()
    var instance_ref: WeakRef = weakref(instance)

    var results := {
        "unloading_calls": 0,
        "unloaded_calls": 0,
        "nested_unload": true,
        "nested_load": true,
        "foreign_load": true,
        "nested_activation": true,
        "nested_deactivation": true,
        "state_mutation": true,
        "pin_accepted": true,
        "lock_acquired": true,
        "instance_alive_during_unloading": false,
        "instance_alive_after_unloading": true,
        "reload_during_completion": true,
        "foreign_load_during_completion": true,
        "lookup_after_unloading": true
    }

    var callback := func(
        _coordinate: Vector2i,
        _previous: int,
        current: int
    ):
        if current == ChunkState.State.UNLOADING:
            results["unloading_calls"] += 1

            results["instance_alive_during_unloading"] = (
                is_instance_valid(instance_ref.get_ref())
            )

            results["nested_unload"] = (
                loader.unload_chunk(record)
            )

            results["nested_load"] = (
                loader.load_chunk(record, scene, config)
            )

            results["foreign_load"] = (
                loader.load_chunk(foreign, scene, config)
            )

            results["nested_activation"] = (
                loader.activate_chunk(record, parent)
            )

            results["nested_deactivation"] = (
                loader.deactivate_chunk(record)
            )

            results["state_mutation"] = (
                record.transition_to(
                    ChunkState.State.UNLOADED
                )
            )

            results["pin_accepted"] = (
                record.pin(&"late_mission")
            )

            var token := record.acquire_transition_lock()

            results["lock_acquired"] = token != null

            if token != null:
                record.release_transition_lock(token)

        elif current == ChunkState.State.UNLOADED:
            results["unloaded_calls"] += 1

            results["instance_alive_after_unloading"] = (
                is_instance_valid(instance_ref.get_ref())
            )

            results["reload_during_completion"] = (
                loader.load_chunk(record, scene, config)
            )

            results["foreign_load_during_completion"] = (
                loader.load_chunk(foreign, scene, config)
            )

            results["lookup_after_unloading"] = (
                loader.has_instance(coordinate)
            )

    record.state_changed.connect(callback)

    check(
        loader.unload_chunk(record),
        "Outer unloading succeeds"
    )

    record.state_changed.disconnect(callback)

    check(
        results["unloading_calls"] == 1,
        "UNLOADING callback executed once"
    )

    check(
        results["unloaded_calls"] == 1,
        "UNLOADED callback executed once"
    )

    check(
        results["instance_alive_during_unloading"],
        "Instance exists before physical destruction"
    )

    check(
        not results["nested_unload"],
        "Nested unloading rejected"
    )

    check(
        not results["nested_load"],
        "Nested loading rejected"
    )

    check(
        not results["foreign_load"],
        "Foreign record loading rejected"
    )

    check(
        not results["nested_activation"],
        "Nested activation rejected"
    )

    check(
        not results["nested_deactivation"],
        "Nested deactivation rejected"
    )

    check(
        not results["state_mutation"],
        "External state mutation rejected"
    )

    check(
        not results["pin_accepted"],
        "New pin rejected during unloading"
    )

    check(
        not results["lock_acquired"],
        "Nested transition lock rejected"
    )

    check(
        not results["instance_alive_after_unloading"],
        "Instance destroyed before completion signal"
    )

    check(
        not results["reload_during_completion"],
        "Reload blocked until operation completes"
    )

    check(
        not results["foreign_load_during_completion"],
        "Coordinate reserved during completion"
    )

    check(
        not results["lookup_after_unloading"],
        "Completed instance no longer accessible"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Final state consistent"
    )

    check(
        foreign.get_state() == ChunkState.State.UNLOADED,
        "Foreign record unchanged"
    )

    check(
        loader.get_instance_count() == 0,
        "No remaining instances"
    )

    check(
        record.get_pin_count() == 0,
        "No unexpected pins"
    )

    var final_token := record.acquire_transition_lock()

    check(
        final_token != null,
        "Transition lock released"
    )

    if final_token != null:
        check(
            record.release_transition_lock(final_token),
            "Final transition lock released"
        )

    check(
        record.pin(&"new_mission"),
        "Pins accepted after unloading completes"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Reload succeeds after operation completes"
    )

    var replacement := loader.get_instance(coordinate)

    check(
        is_instance_valid(replacement),
        "Replacement instance valid"
    )

    check(
        replacement.get_instance_id() != original_id,
        "Replacement has new identity"
    )

    check(
        not loader.unload_chunk(record),
        "New mission pin protects replacement"
    )

    check(
        record.unpin(&"new_mission"),
        "New mission pin released"
    )

    check(
        loader.activate_chunk(record, parent),
        "Replacement activated"
    )

    check(
        loader.deactivate_chunk(record),
        "Replacement deactivated"
    )

    check(
        loader.unload_chunk(record),
        "Replacement unloaded"
    )

    check(
        not is_instance_valid(replacement),
        "Replacement destroyed"
    )

    check(
        loader.get_instance_count() == 0,
        "Final instance count is zero"
    )

    check(
        parent.get_child_count() == 0,
        "No remaining active children"
    )

    parent.free()

    print(
        "[ChunkLoaderUnloadingReentrancy] Passed: ",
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
