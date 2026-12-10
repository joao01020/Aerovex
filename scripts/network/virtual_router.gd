extends "res://scripts/network/virtual_device.gd"

signal topology_changed

enum SecurityLevel {
    OPEN,
    BASIC,
    STANDARD,
    ADVANCED
}

var network_name: String
var security_level: SecurityLevel
var hidden_network: bool = false

var _connected_devices: Array[String] = []


func _init(
    id: String = "",
    ssid: String = "",
    location: Vector3 = Vector3.ZERO,
    coverage: float = 10.0,
    security: SecurityLevel = SecurityLevel.STANDARD
) -> void:
    super(
        id,
        ssid,
        DeviceType.WIFI_ROUTER,
        location,
        coverage
    )

    network_name = ssid.strip_edges()
    security_level = security


func is_valid() -> bool:
    return (
        super.is_valid()
        and not network_name.is_empty()
        and security_level >= SecurityLevel.OPEN
        and security_level <= SecurityLevel.ADVANCED
    )


func is_protected() -> bool:
    return security_level != SecurityLevel.OPEN


func is_discoverable(
    observer_position: Vector3,
    include_hidden: bool = false
) -> bool:
    if hidden_network and not include_hidden:
        return false

    return is_in_range(observer_position)


func connect_device(id: String) -> bool:
    var normalized_id := id.strip_edges()

    if normalized_id.is_empty():
        return false

    if normalized_id == device_id:
        return false

    if _connected_devices.has(normalized_id):
        return false

    _connected_devices.append(normalized_id)

    topology_changed.emit()

    return true


func disconnect_device(id: String) -> bool:
    var normalized_id := id.strip_edges()

    if not _connected_devices.has(normalized_id):
        return false

    _connected_devices.erase(normalized_id)

    topology_changed.emit()

    return true


func has_connected_device(id: String) -> bool:
    return _connected_devices.has(id.strip_edges())


func get_connected_devices() -> Array[String]:
    return _connected_devices.duplicate()


func get_connected_device_count() -> int:
    return _connected_devices.size()


func get_security_name() -> String:
    match security_level:
        SecurityLevel.OPEN:
            return "open"

        SecurityLevel.BASIC:
            return "basic"

        SecurityLevel.STANDARD:
            return "standard"

        SecurityLevel.ADVANCED:
            return "advanced"

        _:
            return "unknown"


func get_information() -> Dictionary:
    var information := super.get_information()

    information["network_name"] = network_name
    information["security_level"] = get_security_name()
    information["protected"] = is_protected()
    information["hidden"] = hidden_network
    information["connected_devices"] = get_connected_devices()

    return information
