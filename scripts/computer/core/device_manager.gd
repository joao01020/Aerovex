extends RefCounted

signal changed

const MAX_PORTS: int = 8

var devices: Dictionary = {}
var ports: Dictionary = {}
var connection_guards: Dictionary = {}


func register_device(device) -> bool:
    if device == null:
        return false

    var id: String = device.device_id

    if id.is_empty() or devices.has(id):
        return false

    if device.connected:
        return false

    devices[id] = device

    changed.emit()

    return true


func get_device(id: String):
    return devices.get(id, null)


func get_available_port() -> String:
    for index in range(MAX_PORTS):
        var address := "/dev/ttyUSB" + str(index)

        if not ports.has(address):
            return address

    return ""


func connect_device(id: String) -> bool:
    if not can_connect(id):
        return false

    var device = get_device(id)

    if device == null or device.connected:
        return false

    var address: String

    if device.device_type == "Mass Storage":
        address = get_available_storage_port()
    else:
        address = get_available_port()

    if address.is_empty():
        return false

    if not device.connect_to_port(address):
        return false

    ports[address] = id

    changed.emit()

    return true


func disconnect_device(id: String) -> bool:
    var device = get_device(id)

    if device == null or not device.connected:
        return false

    var address: String = device.port

    if not device.disconnect_from_port():
        return false

    ports.erase(address)

    changed.emit()

    return true


func unregister_device(id: String) -> bool:
    var device = get_device(id)

    if device == null or device.connected:
        return false

    devices.erase(id)

    changed.emit()

    return true


func get_connected_devices() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for id in devices:
        var device = devices[id]

        if device.connected:
            result.append(device.get_information())

    return result


func get_registered_devices() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for id in devices:
        result.append(devices[id].get_information())

    return result


func get_device_by_port(address: String):
    if not ports.has(address):
        return null

    return get_device(ports[address])


func set_connection_guard(
    id: String,
    guard: Callable
) -> void:
    connection_guards[id] = guard


func can_connect(id: String) -> bool:
    if not devices.has(id):
        return false

    if not connection_guards.has(id):
        return true

    var guard: Callable = connection_guards[id]

    return guard.is_valid() and bool(guard.call())


func get_available_storage_port() -> String:
    for index in range(MAX_PORTS):
        var address := "/dev/sd" + String.chr(98 + index)

        if not ports.has(address):
            return address

    return ""
