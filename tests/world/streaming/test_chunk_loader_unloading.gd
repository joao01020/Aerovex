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

    var coordinate := Vector2i(3, -2)
    var record := ChunkRecord.new(coordinate)
    var foreign := ChunkRecord.new(coordinate)

    var events: Array = []

    record.state_changed.connect(
        func(_coordinate: Vector2i, previous: int, current: int):
            events.append([previous, current])
    )

    check(
        not loader.unload_chunk(null),
        "Null record rejected"
    )

    check(
        not loader.unload_chunk(record),
        "Unloaded record rejected"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Chunk loaded"
    )

    var instance := loader.get_instance(coordinate)
    var original_id := instance.get_instance_id()
    var original_position := instance.position

    foreign.transition_to(ChunkState.State.LOADING)
    foreign.transition_to(ChunkState.State.LOADED)

    check(
        not loader.unload_chunk(foreign),
        "Foreign record rejected"
    )

    check(
        loader.activate_chunk(record, parent),
        "Chunk activated"
    )

    check(
        not loader.unload_chunk(record),
        "Active chunk cannot unload"
    )

    check(
        is_instance_valid(instance),
        "Active instance preserved"
    )

    check(
        loader.deactivate_chunk(record),
        "Chunk deactivated"
    )

    check(
        record.pin(&"mission"),
        "Mission pin registered"
    )

    check(
        record.pin(&"surveillance"),
        "Surveillance pin registered"
    )

    check(
        not loader.unload_chunk(record),
        "Pinned chunk cannot unload"
    )

    check(
        is_instance_valid(instance),
        "Pinned instance preserved"
    )

    check(
        record.unpin(&"mission"),
        "Mission pin released"
    )

    check(
        not loader.unload_chunk(record),
        "Remaining pin prevents unloading"
    )

    check(
        record.unpin(&"surveillance"),
        "Final pin released"
    )

    var token := record.acquire_transition_lock()

    check(token != null, "Transition lock acquired")

    check(
        not loader.unload_chunk(record),
        "Locked record cannot unload"
    )

    check(
        record.release_transition_lock(token),
        "Transition lock released"
    )

    events.clear()

    check(
        loader.unload_chunk(record),
        "Chunk unloaded"
    )

    check(
        not is_instance_valid(instance),
        "Physical instance destroyed"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Final state is UNLOADED"
    )

    check(
        not loader.has_instance(coordinate),
        "Loader no longer owns instance"
    )

    check(
        loader.get_instance(coordinate) == null,
        "Instance lookup returns null"
    )

    check(
        loader.get_instance_count() == 0,
        "No allocated instances remain"
    )

    check(
        parent.get_child_count() == 0,
        "Parent remains empty"
    )

    check(
        events.size() == 2,
        "Exactly two unloading transitions"
    )

    check(
        events == [
            [
                ChunkState.State.LOADED,
                ChunkState.State.UNLOADING
            ],
            [
                ChunkState.State.UNLOADING,
                ChunkState.State.UNLOADED
            ]
        ],
        "Unloading transition order preserved"
    )

    check(
        not loader.unload_chunk(record),
        "Repeated unloading rejected"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Chunk reloaded"
    )

    var replacement := loader.get_instance(coordinate)

    check(
        is_instance_valid(replacement),
        "Replacement instance valid"
    )

    check(
        replacement.get_instance_id() != original_id,
        "Reload creates a new instance"
    )

    check(
        replacement.position == original_position,
        "Regional position preserved"
    )

    check(
        replacement.get_meta("chunk_coordinate") == coordinate,
        "Regional metadata preserved"
    )

    check(
        loader.activate_chunk(record, parent),
        "Replacement instance activated"
    )

    check(
        parent.get_child_count() == 1,
        "No duplicate active instances"
    )

    check(
        loader.deactivate_chunk(record),
        "Replacement instance deactivated"
    )

    check(
        loader.unload_chunk(record),
        "Replacement instance unloaded"
    )

    for cycle in range(20):
        check(
            loader.load_chunk(record, scene, config),
            "Load cycle %d" % cycle
        )

        var current := loader.get_instance(coordinate)

        check(
            is_instance_valid(current),
            "Valid instance in cycle %d" % cycle
        )

        check(
            loader.activate_chunk(record, parent),
            "Activate cycle %d" % cycle
        )

        check(
            loader.deactivate_chunk(record),
            "Deactivate cycle %d" % cycle
        )

        check(
            loader.unload_chunk(record),
            "Unload cycle %d" % cycle
        )

        check(
            not is_instance_valid(current),
            "Instance destroyed in cycle %d" % cycle
        )

        check(
            loader.get_instance_count() == 0,
            "No remaining instances in cycle %d" % cycle
        )

        check(
            record.get_state() == ChunkState.State.UNLOADED,
            "State reset in cycle %d" % cycle
        )

        check(
            parent.get_child_count() == 0,
            "No remaining children in cycle %d" % cycle
        )

    check(
        loader.load_chunk(record, scene, config),
        "Final load succeeds"
    )

    var detached := loader.get_instance(coordinate)

    check(
        loader.unload_chunk(record),
        "Never-activated instance can unload"
    )

    check(
        not is_instance_valid(detached),
        "Detached instance destroyed"
    )

    check(
        loader.get_instance_count() == 0,
        "Final instance count is zero"
    )

    check(
        record.get_pin_count() == 0,
        "No unexpected pins"
    )

    var final_token := record.acquire_transition_lock()

    check(
        final_token != null,
        "No remaining transition lock"
    )

    if final_token != null:
        check(
            record.release_transition_lock(final_token),
            "Final transition lock released"
        )

    parent.free()

    print(
        "[ChunkLoaderUnloading] Passed: ",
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
