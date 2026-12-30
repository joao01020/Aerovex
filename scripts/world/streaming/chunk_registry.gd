extends RefCounted

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

var _chunks: Dictionary = {}


func register_chunk(coordinate: Vector2i) -> ChunkRecord:
    if _chunks.has(coordinate):
        return _chunks[coordinate]

    var record := ChunkRecord.new(coordinate)

    _chunks[coordinate] = record

    return record


func has_chunk(coordinate: Vector2i) -> bool:
    return _chunks.has(coordinate)


func get_chunk(coordinate: Vector2i) -> ChunkRecord:
    return _chunks.get(coordinate) as ChunkRecord


func unregister_chunk(coordinate: Vector2i) -> bool:
    var record := get_chunk(coordinate)

    if record == null:
        return false

    if record.is_pinned():
        return false

    if record.get_state() != ChunkState.State.UNLOADED:
        return false

    return _chunks.erase(coordinate)


func get_chunk_count() -> int:
    return _chunks.size()


func get_chunks() -> Array[ChunkRecord]:
    var records: Array[ChunkRecord] = []

    for record in _chunks.values():
        records.append(record)

    return records


func get_chunks_by_state(state: int) -> Array[ChunkRecord]:
    var records: Array[ChunkRecord] = []

    for record in _chunks.values():
        if record.get_state() == state:
            records.append(record)

    return records


func get_state_distribution() -> Dictionary:
    var distribution: Dictionary = {
        ChunkState.State.UNLOADED: 0,
        ChunkState.State.LOADING: 0,
        ChunkState.State.LOADED: 0,
        ChunkState.State.ACTIVE: 0,
        ChunkState.State.UNLOADING: 0
    }

    for record in _chunks.values():
        distribution[record.get_state()] += 1

    return distribution
