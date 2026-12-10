extends RefCounted

signal power_changed(powered: bool)
signal position_changed(position: Vector3)

enum DeviceType {
    GENERIC,
    WIFI_ROUTER,
    SERVER,
    CAMERA,
    COMPUTER,
    SECURITY_SYSTEM
}

var device_id: String
var display_name: String
var device_type: DeviceType
var world_position: Vector3
var signal_range: float
var powered: bool = true


func _init(
    id: String = "",
    title: String = "",
    type: DeviceType = DeviceType.GENERIC,
    location: Vector3 = Vector3.ZERO,
    coverage: float = 10.0
) -> void:
    device_id = id.strip_edges()
    display_name = title.strip_edges()
    device_type = type
    world_position = location
    signal_range = coverage


func is_valid() -> bool:
    return (
        not device_id.is_empty()
        and not display_name.is_empty()
        and world_position.is_finite()
        and is_finite(signal_range)
        and signal_range > 0.0
    )


func is_operational() -> bool:
    return powered and is_valid()


func set_power(enabled: bool) -> void:
    if powered == enabled:
        return

    powered = enabled
    power_changed.emit(powered)


func update_position(location: Vector3) -> bool:
    if not location.is_finite():
        return false

    if world_position == location:
        return true

    world_position = location
    position_changed.emit(world_position)

    return true


func get_distance(observer_position: Vector3) -> float:
    if not observer_position.is_finite():
        return INF

    if not world_position.is_finite():
        return INF

    return world_position.distance_to(observer_position)


func get_signal_strength(
    observer_position: Vector3
) -> float:
    if not is_operational():
        return 0.0

    var distance := get_distance(observer_position)

    if not is_finite(distance):
        return 0.0

    return clampf(
        1.0 - distance / signal_range,
        0.0,
        1.0
    )


func get_signal_percentage(
    observer_position: Vector3
) -> float:
    return get_signal_strength(observer_position) * 100.0


func is_in_range(observer_position: Vector3) -> bool:
    return get_signal_strength(observer_position) > 0.0


func can_access(
    observer_position: Vector3,
    minimum_signal: float = 0.4
) -> bool:
    if not is_finite(minimum_signal):
        return false

    if minimum_signal <= 0.0 or minimum_signal > 1.0:
        return false

    return (
        get_signal_strength(observer_position)
        >= minimum_signal
    )


func get_information() -> Dictionary:
    return {
        "id": device_id,
        "name": display_name,
        "type": device_type,
        "position": world_position,
        "signal_range": signal_range,
        "powered": powered,
        "operational": is_operational()
    }
