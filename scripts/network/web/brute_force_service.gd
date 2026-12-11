extends RefCounted

signal state_changed(state: int)
signal progress_changed(ratio: float)

const CredentialDictionary = preload(
    "res://scripts/network/web/credential_dictionary.gd"
)

const WebRuntime = preload(
    "res://scripts/network/web/web_runtime.gd"
)

enum State {
    IDLE,
    RUNNING,
    COMPLETED,
    FAILED,
    CANCELLED
}

var _state: State = State.IDLE
var _elapsed: float = 0.0
var _duration: float = 6.0
var _entries: int = 0
var _result: String = ""
var _scenario_success: bool = false


func start(
    runtime: WebRuntime,
    address: String,
    username: String,
    dictionary_id: String
) -> bool:
    if _state == State.RUNNING:
        return false

    if runtime == null or not runtime.initialized:
        return false

    if username.strip_edges().is_empty():
        return false

    if not runtime.registry.has_server(address):
        return false

    var dictionary := CredentialDictionary.get_dictionary(
        dictionary_id
    )

    if dictionary.is_empty():
        return false

    var server := runtime.registry.resolve(address)

    _elapsed = 0.0
    _result = ""
    _duration = float(dictionary["duration"])
    _entries = int(dictionary["entries"])

    # Scripted fictional scenario, not a real credential attack.
    _scenario_success = (
        server.get("id", "") == WebRuntime.CCTV_SERVER_ID
        and username.strip_edges() == "admin"
        and dictionary_id == "basic.list"
    )

    _state = State.RUNNING

    state_changed.emit(_state)
    progress_changed.emit(0.0)

    return true


func update(delta: float) -> void:
    if _state != State.RUNNING:
        return

    if not is_finite(delta) or delta <= 0.0:
        return

    _elapsed = minf(_elapsed + delta, _duration)

    progress_changed.emit(get_progress())

    if _elapsed < _duration:
        return

    if _scenario_success:
        _result = "cctv-demo-42"
        _state = State.COMPLETED
    else:
        _state = State.FAILED

    state_changed.emit(_state)


func cancel() -> bool:
    if _state != State.RUNNING:
        return false

    _result = ""
    _state = State.CANCELLED

    state_changed.emit(_state)

    return true


func get_state() -> State:
    return _state


func get_progress() -> float:
    return clampf(_elapsed / _duration, 0.0, 1.0)


func get_processed_entries() -> int:
    return int(get_progress() * _entries)


func get_total_entries() -> int:
    return _entries


func get_result() -> String:
    return _result


func is_running() -> bool:
    return _state == State.RUNNING
