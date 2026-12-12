extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)
const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)
const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)
const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

var passed: int = 0
var failed: int = 0


class PersistentEntity extends Node3D:
    @export var persistence_id: StringName = &"door"

    var opened: bool = false
    var access_count: int = 0
    var invalid_capture: bool = false
    var reject_restore: bool = false

    func get_persistence_id() -> StringName:
        return persistence_id

    func capture_persistent_state() -> Dictionary:
        if invalid_capture:
            return {"invalid": INF}

        return {
            "opened": opened,
            "access_count": access_count
        }

    func restore_persistent_state(state: Dictionary) -> bool:
        if reject_restore:
            return false

        opened = bool(state.get("opened", false))
        access_count = int(state.get("access_count", 0))

        return true


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)


func make_scene(duplicate_id: bool = false) -> PackedScene:
    var chunk := Node3D.new()

    var door := PersistentEntity.new()
    door.name = "Door"

    chunk.add_child(door)
    door.owner = chunk

    if duplicate_id:
        var duplicate := PersistentEntity.new()
        duplicate.name = "Duplicate"

        chunk.add_child(duplicate)
        duplicate.owner = chunk

    var scene := PackedScene.new()

    check(scene.pack(chunk) == OK, "Scene packed")

    chunk.free()

    return scene


func run_tests() -> void:
    var config := ChunkConfig.new()
    var loader := ChunkLoader.new()
    var persistence := loader.get_persistence()
    var store := persistence.get_store()

    var coordinate := Vector2i(0, 0)
    var other_coordinate := Vector2i(5, 0)

    var record := ChunkRecord.new(coordinate)
    var other_record := ChunkRecord.new(other_coordinate)

    var parent := Node3D.new()
    root.add_child(parent)

    var scene := make_scene()

    check(
        loader.load_chunk(record, scene, config),
        "Initial load"
    )

    check(
        loader.activate_chunk(record, parent),
        "Initial activation"
    )

    for cycle in range(1, 6):
        print("[PersistenceCycle] Starting cycle ", cycle, "/5")

        var chunk := loader.get_instance(coordinate)
        var door := chunk.get_node("Door") as PersistentEntity

        check(
            door.access_count == cycle - 1,
            "Previous state restored"
        )

        door.opened = cycle % 2 == 1
        door.access_count = cycle

        var previous_id := chunk.get_instance_id()
        var previous_ref: WeakRef = weakref(chunk)

        check(
            loader.deactivate_chunk(record),
            "Region deactivated"
        )

        check(
            loader.unload_chunk(record),
            "Region unloaded"
        )

        check(
            previous_ref.get_ref() == null,
            "Physical instance destroyed"
        )

        check(
            record.get_state() == ChunkState.State.UNLOADED,
            "Unloaded state confirmed"
        )

        check(
            store.has_entity(coordinate, &"door"),
            "Entity snapshot preserved"
        )

        var saved := store.get_entity(coordinate, &"door")

        check(
            saved["access_count"] == cycle,
            "Latest counter preserved"
        )

        check(
            saved["opened"] == (cycle % 2 == 1),
            "Latest door state preserved"
        )

        check(
            loader.load_chunk(record, scene, config),
            "Region reconstructed"
        )

        var restored := loader.get_instance(coordinate)

        check(
            restored.get_instance_id() != previous_id,
            "New physical identity"
        )

        var restored_door := (
            restored.get_node("Door") as PersistentEntity
        )

        check(
            restored_door.access_count == cycle,
            "Counter restored before activation"
        )

        check(
            restored_door.opened == (cycle % 2 == 1),
            "Door state restored before activation"
        )

        check(
            loader.activate_chunk(record, parent),
            "Restored region activated"
        )

    # Regional isolation.

    check(
        loader.load_chunk(other_record, scene, config),
        "Independent region loaded"
    )

    var other := loader.get_instance(other_coordinate)
    var other_door := other.get_node("Door") as PersistentEntity

    check(
        other_door.access_count == 0,
        "Regional counter isolated"
    )

    check(
        not other_door.opened,
        "Regional door state isolated"
    )

    check(
        loader.unload_chunk(other_record),
        "Independent region unloaded"
    )

    # Invalid capture must preserve the previous snapshot.

    var chunk := loader.get_instance(coordinate)
    var door := chunk.get_node("Door") as PersistentEntity

    door.access_count = 99
    door.invalid_capture = true

    check(
        loader.deactivate_chunk(record),
        "Modified region deactivated"
    )

    check(
        not loader.unload_chunk(record),
        "Invalid capture blocks unloading"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Failed capture preserves logical state"
    )

    check(
        loader.get_instance(coordinate) == chunk,
        "Failed capture preserves physical instance"
    )

    check(
        store.get_entity(coordinate, &"door")["access_count"] == 5,
        "Failed capture preserves previous snapshot"
    )

    door.invalid_capture = false

    check(
        loader.unload_chunk(record),
        "Valid capture permits unloading"
    )

    check(
        store.get_entity(coordinate, &"door")["access_count"] == 99,
        "Corrected state preserved"
    )

    # Duplicate identifiers must reject loading.

    var duplicate_scene := make_scene(true)

    check(
        not loader.load_chunk(record, duplicate_scene, config),
        "Duplicate identifiers rejected"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Rejected load rolled back"
    )

    check(
        loader.get_instance(coordinate) == null,
        "Rejected instance not registered"
    )

    # Restore failure must not corrupt the saved snapshot.

    var rejected_chunk := Node3D.new()
    var rejected_entity := PersistentEntity.new()

    rejected_entity.reject_restore = true
    rejected_chunk.add_child(rejected_entity)

    check(
        not persistence.restore(coordinate, rejected_chunk),
        "Entity restoration failure propagated"
    )

    rejected_chunk.free()

    check(
        store.get_entity(coordinate, &"door")["access_count"] == 99,
        "Failed restoration preserves snapshot"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Valid reconstruction after rejected load"
    )

    var final_chunk := loader.get_instance(coordinate)
    var final_door := (
        final_chunk.get_node("Door") as PersistentEntity
    )

    check(
        final_door.access_count == 99,
        "Latest valid snapshot restored"
    )

    check(
        loader.unload_chunk(record),
        "Final region unloaded"
    )

    check(
        loader.get_instance_count() == 0,
        "No remaining physical instances"
    )

    check(
        store.get_region_count() == 2,
        "Both regional snapshots retained"
    )

    parent.free()

    print(
        "[ChunkPersistence] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
