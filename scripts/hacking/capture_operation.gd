extends RefCounted

const CredentialFile = preload(
    "res://scripts/hacking/credential_file.gd"
)

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

signal state_changed(new_state: int)
signal credential_captured(filename: String)

enum State {
    IDLE,
    MONITORING,
    CAPTURED,
    INTERRUPTED
}

var state: State = State.IDLE

var _network_id: String = ""
var _network_name: String = ""
var _capture_id: String = ""
var _start_night: int = 0
var _capture_night: int = 0
var _filename: String = ""
var _failure_reason: String = ""

var _credential: CredentialFile


func set_state(new_state: State) -> void:
    if state == new_state:
        return

    state = new_state
    state_changed.emit(state)


func start(
    network_id: String,
    network_name: String,
    capture_id: String,
    current_night: int,
    conditions_valid: bool
) -> bool:
    if state != State.IDLE:
        return false

    if not conditions_valid:
        return false

    if current_night < 1:
        return false

    var candidate := CredentialFile.new(
        network_id,
        network_name,
        capture_id,
        current_night + 1
    )

    if not candidate.is_valid():
        return false

    _network_id = network_id.strip_edges()
    _network_name = network_name.strip_edges()
    _capture_id = capture_id.strip_edges()

    _start_night = current_night
    _capture_night = 0
    _filename = ""
    _failure_reason = ""

    set_state(State.MONITORING)

    return true


func update_conditions(valid: bool) -> bool:
    if state != State.MONITORING:
        return false

    if not valid:
        interrupt("conditions_lost")
        return false

    return true


func on_night_advanced(
    current_night: int,
    conditions_valid: bool,
    storage: DroneStorage
) -> bool:
    if state != State.MONITORING:
        return false

    if not update_conditions(conditions_valid):
        return false

    if current_night <= _start_night:
        return false

    if storage == null:
        interrupt("storage_unavailable")
        return false

    var credential := CredentialFile.new(
        _network_id,
        _network_name,
        _capture_id,
        current_night
    )

    if not credential.is_valid():
        interrupt("invalid_credential")
        return false

    var filename := credential.get_filename()

    if not storage.write_file(
        filename,
        credential.serialize()
    ):
        interrupt("storage_write_failed")
        return false

    _credential = credential
    _filename = filename
    _capture_night = current_night

    set_state(State.CAPTURED)

    credential_captured.emit(filename)

    return true


func interrupt(reason: String = "cancelled") -> bool:
    if state != State.MONITORING:
        return false

    _failure_reason = reason

    set_state(State.INTERRUPTED)

    return true


func is_monitoring() -> bool:
    return state == State.MONITORING


func has_capture() -> bool:
    return state == State.CAPTURED


func get_filename() -> String:
    return _filename


func validate_capture(content: String) -> bool:
    return (
        has_capture()
        and _credential != null
        and _credential.matches_content(content)
    )


func reset() -> bool:
    if state == State.MONITORING:
        return false

    if state == State.CAPTURED:
        return false

    _network_id = ""
    _network_name = ""
    _capture_id = ""
    _start_night = 0
    _capture_night = 0
    _filename = ""
    _failure_reason = ""
    _credential = null

    set_state(State.IDLE)

    return true


func get_information() -> Dictionary:
    return {
        "state": state,
        "network_id": _network_id,
        "network_name": _network_name,
        "capture_id": _capture_id,
        "start_night": _start_night,
        "capture_night": _capture_night,
        "filename": _filename,
        "failure_reason": _failure_reason
    }
