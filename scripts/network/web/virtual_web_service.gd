extends RefCounted

signal server_registered(address: String)
signal server_removed(address: String)

var _servers: Dictionary = {}


func normalize_address(address: String) -> String:
    var normalized := address.strip_edges().to_lower()

    if normalized.begins_with("http://"):
        normalized = normalized.substr(7)
    elif normalized.begins_with("https://"):
        normalized = normalized.substr(8)

    while normalized.ends_with("/"):
        normalized = normalized.left(-1)

    return normalized


func is_valid_address(address: String) -> bool:
    var normalized := normalize_address(address)

    if normalized.is_empty():
        return false

    if not normalized.is_valid_ip_address():
        return false

    return normalized.split(".").size() == 4


func register_server(
    address: String,
    information: Dictionary
) -> bool:
    if not is_valid_address(address):
        return false

    if information.is_empty():
        return false

    var normalized := normalize_address(address)

    if _servers.has(normalized):
        return false

    _servers[normalized] = information.duplicate(true)

    server_registered.emit(normalized)

    return true


func unregister_server(address: String) -> bool:
    var normalized := normalize_address(address)

    if not _servers.erase(normalized):
        return false

    server_removed.emit(normalized)

    return true


func has_server(address: String) -> bool:
    return _servers.has(normalize_address(address))


func resolve(address: String) -> Dictionary:
    var normalized := normalize_address(address)

    if not _servers.has(normalized):
        return {}

    return _servers[normalized].duplicate(true)


func get_server_count() -> int:
    return _servers.size()


func get_addresses() -> PackedStringArray:
    var addresses := PackedStringArray()

    for address in _servers.keys():
        addresses.append(str(address))

    addresses.sort()

    return addresses
