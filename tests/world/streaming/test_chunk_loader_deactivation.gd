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

    var coordinate := Vector2i(2, -1)

    var record := ChunkRecord.new(coordinate)
    var foreign := ChunkRecord.new(coordinate)

    check(
        not loader.deactivate_chunk(null),
        "Null record rejected"
    )

    check(
        not loader.deactivate_chunk(record),
        "Unloaded record rejected"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Chunk loaded"
    )

    check(
        not loader.deactivate_chunk(record),
        "Inactive chunk rejected"
    )

    check(
        loader.activate_chunk(record, parent),
        "Chunk activated"
    )

    var instance := loader.get_instance(coordinate)
    var instance_id := instance.get_instance_id()
    var original_position := instance.position

    check(
        instance.get_parent() == parent,
        "Instance attached"
    )

    check(
        instance.is_inside_tree(),
        "Instance inside tree"
    )

    foreign.transition_to(ChunkState.State.LOADING)
    foreign.transition_to(ChunkState.State.LOADED)
    foreign.transition_to(ChunkState.State.ACTIVE)

    check(
        not loader.deactivate_chunk(foreign),
        "Foreign record rejected"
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
        not loader.deactivate_chunk(record),
        "Pinned chunk protected"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Pinned chunk remains active"
    )

    check(
        instance.get_parent() == parent,
        "Pinned instance remains attached"
    )

    check(
        record.unpin(&"mission"),
        "Mission pin released"
    )

    check(
        not loader.deactivate_chunk(record),
        "Remaining pin preserves protection"
    )

    check(
        record.unpin(&"surveillance"),
        "Final pin released"
    )

    var token := record.acquire_transition_lock()

    check(token != null, "Transition lock acquired")

    check(
        not loader.deactivate_chunk(record),
        "Locked record protected"
    )

    check(
        instance.get_parent() == parent,
        "Locked instance remains attached"
    )

    check(
        record.release_transition_lock(token),
        "Transition lock released"
    )

    check(
        loader.deactivate_chunk(record),
        "Chunk deactivated"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "State returned to LOADED"
    )

    check(
        is_instance_valid(instance),
        "Instance remains allocated"
    )

    check(
        instance.get_parent() == null,
        "Instance detached"
    )

    check(
        not instance.is_inside_tree(),
        "Instance outside tree"
    )

    check(
        loader.has_instance(coordinate),
        "Loader retains instance"
    )

    check(
        loader.get_instance_count() == 1,
        "Exactly one allocated instance"
    )

    check(
        parent.get_child_count() == 0,
        "Parent contains no active chunks"
    )

    check(
        not loader.deactivate_chunk(record),
        "Repeated deactivation rejected"
    )

    check(
        not loader.load_chunk(record, scene, config),
        "Duplicate loading rejected"
    )

    check(
        loader.activate_chunk(record, parent),
        "Chunk reactivated"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "State returned to ACTIVE"
    )

    check(
        loader.get_instance(coordinate).get_instance_id()
        == instance_id,
        "Original instance reused"
    )

    check(
        instance.position == original_position,
        "Position preserved"
    )

    check(
        instance.get_parent() == parent,
        "Instance attached again"
    )

    check(
        parent.get_child_count() == 1,
        "No duplicate children"
    )

    for cycle in range(10):
        check(
            loader.deactivate_chunk(record),
            "Deactivation cycle %d" % cycle
        )

        check(
            loader.activate_chunk(record, parent),
            "Reactivation cycle %d" % cycle
        )

        check(
            loader.get_instance(coordinate).get_instance_id()
            == instance_id,
            "Instance identity preserved in cycle %d" % cycle
        )

    check(
        loader.get_instance_count() == 1,
        "Instance count stable after repeated cycles"
    )

    check(
        parent.get_child_count() == 1,
        "Child count stable after repeated cycles"
    )

    check(
        record.get_pin_count() == 0,
        "No unexpected pins"
    )

    parent.free()

    check(
        loader.get_instance_count() == 0,
        "Destroyed instance recovered"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Record recovered after parent destruction"
    )

    print(
        "[ChunkLoaderDeactivation] Passed: ",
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
