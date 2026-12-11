extends RefCounted

signal session_started(server_id: String, username: String)
signal session_ended(server_id: String)

var _accounts: Dictionary = {}
var _sessions: Dictionary = {}


func register_account(
    server_id: String,
    username: String,
    password: String
) -> bool:
    if server_id.strip_edges().is_empty():
        return false

    if username.strip_edges().is_empty():
        return false

    if password.is_empty():
        return false

    if not _accounts.has(server_id):
        _accounts[server_id] = {}

    var accounts: Dictionary = _accounts[server_id]

    if accounts.has(username):
        return false

    accounts[username] = password.sha256_text()

    return true


func authenticate(
    server_id: String,
    username: String,
    password: String
) -> bool:
    if not _accounts.has(server_id):
        return false

    var accounts: Dictionary = _accounts[server_id]

    if not accounts.has(username):
        return false

    if accounts[username] != password.sha256_text():
        return false

    _sessions[server_id] = username

    session_started.emit(server_id, username)

    return true


func is_authenticated(server_id: String) -> bool:
    return _sessions.has(server_id)


func get_session_user(server_id: String) -> String:
    return str(_sessions.get(server_id, ""))


func logout(server_id: String) -> bool:
    if not _sessions.erase(server_id):
        return false

    session_ended.emit(server_id)

    return true


func get_session_count() -> int:
    return _sessions.size()
