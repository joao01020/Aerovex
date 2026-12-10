extends RefCounted

const VirtualDevice = preload(
    "res://scripts/network/virtual_device.gd"
)

const VirtualRouter = preload(
    "res://scripts/network/virtual_router.gd"
)

const VirtualServer = preload(
    "res://scripts/network/virtual_server.gd"
)

signal device_registered(device_id: String)
signal device_removed(device_id: String)
signal topology_changed

var _devices: Dictionary = {}


func register_device(device: VirtualDevice) -> bool:
    if device == null:
        return false

    if not device.is_valid():
        return false

    if _devices.has(device.device_id):
        return false

    _devices[device.device_id] = device

    device_registered.emit(device.device_id)

    return true


func has_device(id: String) -> bool:
    return _devices.has(id)


func get_device(id: String) -> VirtualDevice:
    return _devices.get(id)


func get_device_count() -> int:
    return _devices.size()


func get_all_devices() -> Array[VirtualDevice]:
    var devices: Array[VirtualDevice] = []

    for device in _devices.values():
        devices.append(device)

    return devices


func get_devices_by_type(
    type: VirtualDevice.DeviceType
) -> Array[VirtualDevice]:
    var devices: Array[VirtualDevice] = []

    for device in _devices.values():
        if device.device_type == type:
            devices.append(device)

    return devices


func remove_device(id: String) -> bool:
    if not has_device(id):
        return false

    var device := get_device(id)

    if device is VirtualRouter:
        if device.get_connected_device_count() > 0:
            return false

        for candidate in _devices.values():
            if candidate is VirtualServer:
                if candidate.is_connected_to(id):
                    return false

    for candidate in _devices.values():
        if candidate is VirtualRouter:
            candidate.disconnect_device(id)

    _devices.erase(id)

    device_removed.emit(id)
    topology_changed.emit()

    return true


func connect_devices(
    router_id: String,
    device_id: String
) -> bool:
    var router := get_device(router_id) as VirtualRouter
    var device := get_device(device_id)

    if router == null or device == null:
        return false

    if router == device:
        return false

    if not router.is_valid() or not device.is_valid():
        return false

    if device is VirtualServer:
        if not device.is_connected_to(router_id):
            return false

    if not router.connect_device(device_id):
        return false

    topology_changed.emit()

    return true


func disconnect_devices(
    router_id: String,
    device_id: String
) -> bool:
    var router := get_device(router_id) as VirtualRouter

    if router == null:
        return false

    if not router.disconnect_device(device_id):
        return false

    topology_changed.emit()

    return true


func get_connected_devices(
    router_id: String
) -> Array[VirtualDevice]:
    var devices: Array[VirtualDevice] = []

    var router := get_device(router_id) as VirtualRouter

    if router == null:
        return devices

    for id in router.get_connected_devices():
        var device := get_device(id)

        if device == null:
            continue

        if device is VirtualServer:
            if not device.is_connected_to(router_id):
                continue

        devices.append(device)

    return devices


func get_available_servers(
    router_id: String
) -> Array[VirtualServer]:
    var servers: Array[VirtualServer] = []

    var router := get_device(router_id) as VirtualRouter

    if router == null or not router.is_operational():
        return servers

    for device in get_connected_devices(router_id):
        if device is VirtualServer:
            if device.is_operational():
                servers.append(device)

    return servers


func scan_networks(
    observer_position: Vector3,
    include_hidden: bool = false
) -> Array[Dictionary]:
    var results: Array[Dictionary] = []

    if not observer_position.is_finite():
        return results

    for device in _devices.values():
        if not device is VirtualRouter:
            continue

        var router := device as VirtualRouter

        if not router.is_discoverable(
            observer_position,
            include_hidden
        ):
            continue

        results.append({
            "id": router.device_id,
            "network_name": router.network_name,
            "security": router.get_security_name(),
            "distance": router.get_distance(observer_position),
            "signal": router.get_signal_strength(observer_position),
            "signal_percentage": router.get_signal_percentage(
                observer_position
            ),
            "accessible": router.can_access(observer_position)
        })

    results.sort_custom(
        func(a: Dictionary, b: Dictionary) -> bool:
            if a["signal"] == b["signal"]:
                return a["id"] < b["id"]

            return a["signal"] > b["signal"]
    )

    return results
