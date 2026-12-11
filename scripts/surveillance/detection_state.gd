extends RefCounted

signal exposure_changed(ratio: float)
signal detection_confirmed

enum State {
    SAFE,
    EXPOSED,
    DETECTED
}

const DEFAULT_DETECTION_TIME: float = 3.0

var _detection_time: float = DEFAULT_DETECTION_TIME
var _exposure_time: float = 0.0
var _state: State = State.SAFE


func _init(
    detection_time: float = DEFAULT_DETECTION_TIME
) -> void:
    if is_finite(detection_time) and detection_time > 0.0:
        _detection_time = detection_time


func update(exposed: bool, delta: float) -> void:
    if not is_finite(delta) or delta < 0.0:
        return

    if _state == State.DETECTED:
        return

    if not exposed:
        reset()
        return

    if delta == 0.0:
        return

    _state = State.EXPOSED

    _exposure_time = minf(
        _exposure_time + delta,
        _detection_time
    )

    if (
        _exposure_time >= _detection_time
        or is_equal_approx(
            _exposure_time,
            _detection_time
        )
    ):
        _exposure_time = _detection_time
        _state = State.DETECTED

        exposure_changed.emit(1.0)
        detection_confirmed.emit()
        return

    exposure_changed.emit(get_exposure_ratio())


func reset() -> void:
    var changed := (
        _state != State.SAFE
        or _exposure_time != 0.0
    )

    _exposure_time = 0.0
    _state = State.SAFE

    if changed:
        exposure_changed.emit(0.0)


func get_state() -> State:
    return _state


func get_exposure_time() -> float:
    return _exposure_time


func get_detection_time() -> float:
    return _detection_time


func get_exposure_ratio() -> float:
    return clampf(
        _exposure_time / _detection_time,
        0.0,
        1.0
    )


func is_detected() -> bool:
    return _state == State.DETECTED


func is_exposed() -> bool:
    return _state == State.EXPOSED
