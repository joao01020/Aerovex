extends RefCounted

signal state_changed(state: int)

enum State {
    INACTIVE,
    RETURN_TO_LAUNCH,
    LAND_AND_DISARM,
    COLLECT_DRONE,
    RETURN_TO_COMPUTER,
    REMOVE_EVIDENCE,
    RESOLVED
}

enum TargetType {
    DRONE,
    PLAYER
}

var _target_type: TargetType = TargetType.DRONE

var _state: State = State.INACTIVE
var _camera_id: String = ""
var _launch_position: Vector3 = Vector3.ZERO


func begin(
    camera_id: String,
    launch_position: Vector3,
    target_type: TargetType = TargetType.DRONE
) -> bool:
    if is_active():
        return false

    if camera_id.strip_edges().is_empty():
        return false

    if not launch_position.is_finite():
        return false

    _camera_id = camera_id
    _launch_position = launch_position
    _target_type = target_type

    if _target_type == TargetType.PLAYER:
        _state = State.RETURN_TO_COMPUTER
    else:
        _state = State.RETURN_TO_LAUNCH

    state_changed.emit(_state)

    return true


func advance(expected_state: State) -> bool:
    if not is_active():
        return false

    if _state != expected_state:
        return false

    match _state:
        State.RETURN_TO_LAUNCH:
            _state = State.LAND_AND_DISARM

        State.LAND_AND_DISARM:
            _state = State.COLLECT_DRONE

        State.COLLECT_DRONE:
            _state = State.RETURN_TO_COMPUTER

        State.RETURN_TO_COMPUTER:
            _state = State.REMOVE_EVIDENCE

        _:
            return false

    state_changed.emit(_state)

    return true


func resolve() -> bool:
    if _state != State.REMOVE_EVIDENCE:
        return false

    _state = State.RESOLVED
    state_changed.emit(_state)

    return true


func is_active() -> bool:
    return (
        _state != State.INACTIVE
        and _state != State.RESOLVED
    )


func get_state() -> State:
    return _state


func get_camera_id() -> String:
    return _camera_id


func get_launch_position() -> Vector3:
    return _launch_position


func get_target_type() -> TargetType:
    return _target_type


func requires_drone_recovery() -> bool:
    return _target_type == TargetType.DRONE
