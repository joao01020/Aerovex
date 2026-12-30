extends RefCounted

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

var grace_period: float = 3.0

var _entries: Dictionary = {}


func is_valid() -> bool:
    return (
        is_finite(grace_period)
        and grace_period >= 0.0
    )


func update(
    registry: ChunkRegistry,
    candidates: Array[Vector2i],
    delta: float
) -> bool:
    if registry == null or not is_valid():
        clear()
        return false

    if not is_finite(delta) or delta < 0.0:
        clear()
        return false

    var next_entries: Dictionary = {}

    for coordinate in candidates:
        if next_entries.has(coordinate):
            continue

        var record := registry.get_chunk(coordinate)

        if not _is_eligible(record):
            continue

        var elapsed: float = 0.0

        if _entries.has(coordinate):
            var previous: Dictionary = _entries[coordinate]

            if (
                previous["record"] == record
                and previous["state"] == record.get_state()
            ):
                elapsed = minf(
                    previous["elapsed"] + delta,
                    grace_period
                )

        next_entries[coordinate] = {
            "record": record,
            "state": record.get_state(),
            "elapsed": elapsed
        }

    _entries = next_entries

    return true


func can_release(record: ChunkRecord) -> bool:
    if not is_valid() or not _is_eligible(record):
        return false

    var coordinate := record.get_coordinate()

    if not _entries.has(coordinate):
        return false

    var entry: Dictionary = _entries[coordinate]

    return (
        entry["record"] == record
        and entry["state"] == record.get_state()
        and entry["elapsed"] >= grace_period
    )


func get_elapsed(coordinate: Vector2i) -> float:
    if not _entries.has(coordinate):
        return 0.0

    return float(_entries[coordinate]["elapsed"])


func get_tracked_count() -> int:
    return _entries.size()


func forget(coordinate: Vector2i) -> void:
    _entries.erase(coordinate)


func clear() -> void:
    _entries.clear()


func _is_eligible(record: ChunkRecord) -> bool:
    if record == null or record.is_pinned():
        return false

    return (
        record.get_state() == ChunkState.State.ACTIVE
        or record.get_state() == ChunkState.State.LOADED
    )
