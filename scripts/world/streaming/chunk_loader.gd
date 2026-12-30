extends RefCounted

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkPersistence = preload(
    "res://scripts/world/streaming/chunk_persistence.gd"
)

var _persistence := ChunkPersistence.new()

var _instances: Dictionary = {}
var _records: Dictionary = {}
var _loading_coordinates: Dictionary = {}
var _is_disposing: bool = false


func load_chunk(
    record: ChunkRecord,
    scene: PackedScene,
    config: ChunkConfig
) -> bool:
    if _is_disposing:
        return false

    if record == null or scene == null:
        return false

    if config == null or not config.is_valid():
        return false

    if not scene.can_instantiate():
        return false

    var coordinate := record.get_coordinate()

    _recover_missing_instance(coordinate)

    if _instances.has(coordinate):
        return false

    if _loading_coordinates.has(coordinate):
        return false

    if record.get_state() != ChunkState.State.UNLOADED:
        return false

    _loading_coordinates[coordinate] = true

    if not record.transition_to(ChunkState.State.LOADING):
        _loading_coordinates.erase(coordinate)
        return false

    var instance := scene.instantiate()

    if not instance is Node3D:
        if instance != null:
            instance.free()

        record.transition_to(ChunkState.State.UNLOADED)
        _loading_coordinates.erase(coordinate)
        return false

    var chunk := instance as Node3D

    chunk.name = "Chunk_%d_%d" % [
        coordinate.x,
        coordinate.y
    ]

    chunk.position = config.chunk_to_center(coordinate)
    chunk.set_meta("chunk_coordinate", coordinate)

    if not _persistence.restore(coordinate, chunk):
        if is_instance_valid(chunk):
            chunk.free()

        record.transition_to(ChunkState.State.UNLOADED)
        _loading_coordinates.erase(coordinate)
        return false

    _instances[coordinate] = chunk
    _records[coordinate] = record

    if not record.transition_to(ChunkState.State.LOADED):
        _instances.erase(coordinate)
        _records.erase(coordinate)
        chunk.free()
        _loading_coordinates.erase(coordinate)
        return false

    _loading_coordinates.erase(coordinate)

    return true


func activate_chunk(
    record: ChunkRecord,
    parent: Node3D
) -> bool:
    if _is_disposing:
        return false

    if record == null or not is_instance_valid(parent):
        return false

    if not parent.is_inside_tree():
        return false

    if parent.is_queued_for_deletion():
        return false

    if record.get_state() != ChunkState.State.LOADED:
        return false

    var coordinate := record.get_coordinate()

    if _loading_coordinates.has(coordinate):
        return false

    if _records.get(coordinate) != record:
        return false

    var chunk := get_instance(coordinate)

    if chunk == null or chunk.get_parent() != null:
        return false

    if chunk.is_queued_for_deletion():
        return false

    var token := record.acquire_transition_lock()

    if token == null:
        return false

    parent.add_child(chunk)

    if not is_instance_valid(chunk):
        record.release_transition_lock(token)
        return false

    if (
        not is_instance_valid(parent)
        or chunk.get_parent() != parent
        or not chunk.is_inside_tree()
        or chunk.is_queued_for_deletion()
        or parent.is_queued_for_deletion()
    ):
        if is_instance_valid(parent):
            if chunk.get_parent() == parent:
                parent.remove_child(chunk)

        record.release_transition_lock(token)
        return false

    if not record.transition_to(
        ChunkState.State.ACTIVE,
        token
    ):
        parent.remove_child(chunk)
        record.release_transition_lock(token)
        return false

    record.release_transition_lock(token)

    return true


func deactivate_chunk(record: ChunkRecord) -> bool:
    if _is_disposing:
        return false

    if record == null:
        return false

    if record.get_state() != ChunkState.State.ACTIVE:
        return false

    if record.is_pinned():
        return false

    var coordinate := record.get_coordinate()

    if _loading_coordinates.has(coordinate):
        return false

    if _records.get(coordinate) != record:
        return false

    var chunk := get_instance(coordinate)

    if not is_instance_valid(chunk):
        return false

    if not chunk.is_inside_tree():
        return false

    if chunk.is_queued_for_deletion():
        return false

    var parent := chunk.get_parent()

    if not is_instance_valid(parent):
        return false

    if parent.is_queued_for_deletion():
        return false

    var token := record.acquire_transition_lock()

    if token == null:
        return false

    _loading_coordinates[coordinate] = true

    parent.remove_child(chunk)

    if not is_instance_valid(chunk):
        record.recover_missing_instance(token)

        _instances.erase(coordinate)
        _records.erase(coordinate)

        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)

        return false

    if chunk.get_parent() != null:
        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)

        return false

    if record.is_pinned():
        if (
            not chunk.is_queued_for_deletion()
            and is_instance_valid(parent)
            and parent.is_inside_tree()
            and not parent.is_queued_for_deletion()
        ):
            parent.add_child(chunk)

        # Preserve logical consistency when rollback is impossible.
        if not is_instance_valid(chunk):
            _instances.erase(coordinate)
            _records.erase(coordinate)
            record.recover_missing_instance(token)
        elif chunk.get_parent() == null:
            record.transition_to(
                ChunkState.State.LOADED,
                token
            )

        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)

        return false

    if not record.transition_to(
        ChunkState.State.LOADED,
        token
    ):
        if is_instance_valid(parent):
            if not parent.is_queued_for_deletion():
                parent.add_child(chunk)

        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)

        return false

    record.release_transition_lock(token)
    _loading_coordinates.erase(coordinate)

    return true


func unload_chunk(record: ChunkRecord) -> bool:
    if _is_disposing:
        return false

    if record == null:
        return false

    if record.get_state() != ChunkState.State.LOADED:
        return false

    if record.is_pinned():
        return false

    var coordinate := record.get_coordinate()

    if _loading_coordinates.has(coordinate):
        return false

    if _records.get(coordinate) != record:
        return false

    var chunk := get_instance(coordinate)

    if not is_instance_valid(chunk):
        return false

    if chunk.get_parent() != null:
        return false

    if chunk.is_inside_tree():
        return false

    if chunk.is_queued_for_deletion():
        return false

    var token := record.acquire_transition_lock()

    if token == null:
        return false

    _loading_coordinates[coordinate] = true

    if not _persistence.capture(coordinate, chunk):
        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)
        return false

    if not is_instance_valid(chunk):
        record.recover_missing_instance(token)
        _instances.erase(coordinate)
        _records.erase(coordinate)
        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)
        return false

    if chunk.is_queued_for_deletion() or chunk.get_parent() != null:
        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)
        return false

    if not record.transition_to(
        ChunkState.State.UNLOADING,
        token
    ):
        record.release_transition_lock(token)
        _loading_coordinates.erase(coordinate)

        return false

    # Remove ownership before destroying the physical instance.
    _instances.erase(coordinate)
    _records.erase(coordinate)

    if is_instance_valid(chunk):
        chunk.free()

    var completed := record.transition_to(
        ChunkState.State.UNLOADED,
        token
    )

    record.release_transition_lock(token)
    _loading_coordinates.erase(coordinate)

    return completed


func _recover_missing_instance(coordinate: Vector2i) -> void:
    if _is_disposing:
        return

    if _loading_coordinates.has(coordinate):
        return

    if not _instances.has(coordinate):
        return

    if is_instance_valid(_instances.get(coordinate)):
        return

    var record := _records.get(coordinate) as ChunkRecord

    if record == null:
        _instances.erase(coordinate)
        _records.erase(coordinate)
        return

    var token := record.acquire_transition_lock()

    if token == null:
        return

    _loading_coordinates[coordinate] = true

    if record.recover_missing_instance(token):
        _instances.erase(coordinate)
        _records.erase(coordinate)

    record.release_transition_lock(token)

    _loading_coordinates.erase(coordinate)


func get_instance(coordinate: Vector2i) -> Node3D:
    _recover_missing_instance(coordinate)

    var instance = _instances.get(coordinate)

    if not is_instance_valid(instance):
        return null

    if instance.is_queued_for_deletion():
        return null

    return instance as Node3D


func has_instance(coordinate: Vector2i) -> bool:
    return get_instance(coordinate) != null


func get_instance_count() -> int:
    for coordinate in _instances.keys():
        _recover_missing_instance(coordinate)

    var count: int = 0

    for instance in _instances.values():
        if not is_instance_valid(instance):
            continue

        if instance.is_queued_for_deletion():
            continue

        count += 1

    return count


func _notification(what: int) -> void:
    if what != NOTIFICATION_PREDELETE:
        return

    _is_disposing = true

    for coordinate in _instances.keys():
        var instance = _instances.get(coordinate)

        if is_instance_valid(instance):
            if instance.get_parent() != null:
                continue

            instance.free()

        var record := _records.get(coordinate) as ChunkRecord

        _instances.erase(coordinate)
        _records.erase(coordinate)

        if record == null:
            continue

        var token := record.acquire_transition_lock()

        if token == null:
            continue

        record.recover_missing_instance(token)
        record.release_transition_lock(token)

    _instances.clear()
    _records.clear()
    _loading_coordinates.clear()


func get_persistence() -> ChunkPersistence:
    return _persistence
