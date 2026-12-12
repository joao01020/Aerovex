extends RefCounted

const MAX_FAILURE_COUNT: int = 6
const MAX_RETRY_DELAY: int = 32

var _failures: Dictionary = {}


func can_attempt(
    coordinate: Vector2i,
    current_update: int
) -> bool:
    if current_update < 0:
        return false

    if not _failures.has(coordinate):
        return true

    var entry: Dictionary = _failures[coordinate]

    return current_update >= int(entry["next_update"])


func record_failure(
    coordinate: Vector2i,
    current_update: int
) -> bool:
    if current_update < 0:
        return false

    if not can_attempt(coordinate, current_update):
        return false

    var failure_count := mini(
        get_failure_count(coordinate) + 1,
        MAX_FAILURE_COUNT
    )

    var delay := mini(
        1 << (failure_count - 1),
        MAX_RETRY_DELAY
    )

    _failures[coordinate] = {
        "count": failure_count,
        "next_update": current_update + delay + 1
    }

    return true


func record_success(coordinate: Vector2i) -> void:
    _failures.erase(coordinate)


func get_failure_count(coordinate: Vector2i) -> int:
    if not _failures.has(coordinate):
        return 0

    var entry: Dictionary = _failures[coordinate]

    return int(entry["count"])


func get_next_update(coordinate: Vector2i) -> int:
    if not _failures.has(coordinate):
        return 0

    var entry: Dictionary = _failures[coordinate]

    return int(entry["next_update"])


func get_tracked_count() -> int:
    return _failures.size()


func clear() -> void:
    _failures.clear()
