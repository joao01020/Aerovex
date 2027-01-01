extends RefCounted

signal night_changed(previous_night: int, current_night: int)

const WAKE_HOUR: float = 23.0
const INITIAL_NIGHT: int = 1

var _current_night: int = INITIAL_NIGHT


func get_current_night() -> int:
    return _current_night


func get_wake_hour() -> float:
    return WAKE_HOUR


func advance_night() -> int:
    var previous_night := _current_night

    _current_night += 1

    night_changed.emit(
        previous_night,
        _current_night
    )

    return _current_night


func get_night_identifier() -> String:
    return "%02d" % _current_night


func get_information() -> Dictionary:
    return {
        "current_night": _current_night,
        "wake_hour": WAKE_HOUR,
        "elapsed_nights": _current_night - INITIAL_NIGHT
    }


func restore_night(value: int) -> bool:
    if value < INITIAL_NIGHT or value > 2147483647:
        return false

    _current_night = value
    return true
