extends RefCounted
## Save only settled, disarmed aircraft. Restore state without replaying
## collisions, collection events, damage signals or motor arming.

const Drone = preload("res://scripts/flight/drone.gd")
const Telemetry = preload("res://scripts/telemetry/flight_telemetry.gd")
const Inventory = preload("res://scripts/inventory/player_inventory.gd")
const AircraftState = preload("res://scripts/aircraft/aircraft_state.gd")
const Battery = preload("res://scripts/aircraft/drone_battery.gd")
const ReturnToHome = preload("res://scripts/aircraft/drone_return_to_home.gd")

const MAX_POSITION := 100000.0
const MAX_REST_SPEED := 0.25
const SNAPSHOT_VERSION := 1

var drone: Drone
var telemetry: Telemetry
var inventory: Inventory


func _init(aircraft: Drone, flight_telemetry: Telemetry, player_inventory: Inventory) -> void:
    drone = aircraft
    telemetry = flight_telemetry
    inventory = player_inventory


func dependencies_available() -> bool:
    return (
        is_instance_valid(drone)
        and is_instance_valid(telemetry)
        and is_instance_valid(inventory)
        and drone.is_node_ready()
        and drone.is_inside_tree()
        and telemetry.is_node_ready()
        and telemetry.drone == drone
        and is_instance_valid(drone.damage_system)
        and is_instance_valid(drone.drone_visual)
        and is_instance_valid(drone.crash_effects)
        and is_instance_valid(telemetry.battery)
    )


func get_rest_location() -> String:
    if drone.stored:
        return "stored"
    if drone.damage_system.destroyed:
        if drone.damaged_recovery_enabled:
            if drone.wreck_supported and drone.wreck_rest_time >= drone.WRECK_REST_REQUIRED:
                return "wreck"
        elif drone.recovery_supported:
            return "wreck"
        return ""
    if drone.grounded:
        return "landed"
    if drone.recovery_supported:
        return "supported"
    return ""


func can_capture(include_maintenance: bool = false) -> bool:
    if not dependencies_available():
        return false

    if (
        (drone.repair_in_progress and not include_maintenance)
        or drone.reset_requested
        or drone.recovery_requested
        or drone.controls_enabled
        or drone.return_to_home.active()
        or is_instance_valid(drone.grid_pull_session.active_cable())
    ):
        return false

    var destroyed: bool = drone.damage_system.destroyed
    var state: int = drone.aircraft_state.current

    if destroyed:
        if state != AircraftState.State.DESTROYED:
            return false
    elif state != AircraftState.State.DISARMED:
        return false

    # Inventory is authoritative only when it references THIS world drone.
    if inventory.has_drone() and inventory.stored_drone != drone:
        return false
    if drone.stored != (inventory.stored_drone == drone):
        return false
    if drone.charging_connected and (not drone.stored or not telemetry.drone_status_enabled):
        return false
    if drone.stored:
        if not drone.freeze or drone.visible or drone.collision_layer != 0 or drone.collision_mask != 0:
            return false
    elif drone.freeze or not drone.visible:
        return false

    if drone.linear_velocity.length() > MAX_REST_SPEED or drone.angular_velocity.length() > MAX_REST_SPEED:
        return false

    return not get_rest_location().is_empty()


func export_save_state() -> Dictionary:
    return export_aircraft_state(false)


func export_aircraft_state(include_maintenance: bool) -> Dictionary:
    if not can_capture(include_maintenance):
        return {}

    var pose := drone.global_transform
    var damage = drone.damage_system
    var battery := telemetry.battery

    return {
        "version": SNAPSHOT_VERSION,
        "location": get_rest_location(),
        "position": encode_vector(pose.origin),
        "basis": encode_vector(pose.basis.x) + encode_vector(pose.basis.y) + encode_vector(pose.basis.z),
        "flight_mode": int(drone.flight_mode),
        "battery_wh": float(battery.remaining_wh),
        "flight_time": float(telemetry.flight_time),
        "charging": drone.charging_connected,
        "status_elapsed": float(telemetry.status_elapsed),
        "charging_elapsed": float(telemetry.charging_elapsed) if drone.charging_connected else 0.0,
        "damage": {
            "integrity": float(damage.integrity),
            "motor_health": damage.motor_health.duplicate(),
            "destroyed": bool(damage.destroyed),
            "last_impact": float(damage.last_impact),
            "impact_count": int(damage.impact_count),
            "impact_cooldown": float(damage.impact_cooldown)
        },
        "launch": {
            "valid": drone.has_launch_position,
            "position": encode_vector(drone.last_launch_position)
        },
        "home": {
            "valid": drone.return_to_home.home_valid,
            "position": encode_vector(drone.return_to_home.home)
        }
    }


func encode_vector(value: Vector3) -> Array:
    return [float(value.x), float(value.y), float(value.z)]


func decode_vector(value: Array, offset: int = 0) -> Vector3:
    return Vector3(value[offset], value[offset + 1], value[offset + 2])


func valid_float(value: Variant, minimum: float, maximum: float) -> bool:
    return value is float and is_finite(value) and value >= minimum and value <= maximum


func valid_vector(value: Variant) -> bool:
    if not value is Array or value.size() != 3:
        return false
    for coordinate in value:
        if not valid_float(coordinate, -MAX_POSITION, MAX_POSITION):
            return false
    return true


func valid_basis(value: Variant) -> bool:
    if not value is Array or value.size() != 9:
        return false
    for coordinate in value:
        if not valid_float(coordinate, -1.01, 1.01):
            return false

    var basis := Basis(decode_vector(value), decode_vector(value, 3), decode_vector(value, 6))
    # Rigid-body transforms must not be scaled, sheared or mirrored.
    var tolerance := 0.002
    return (
        absf(basis.x.length_squared() - 1.0) <= tolerance
        and absf(basis.y.length_squared() - 1.0) <= tolerance
        and absf(basis.z.length_squared() - 1.0) <= tolerance
        and absf(basis.x.dot(basis.y)) <= tolerance
        and absf(basis.x.dot(basis.z)) <= tolerance
        and absf(basis.y.dot(basis.z)) <= tolerance
        and absf(basis.determinant() - 1.0) <= tolerance
    )


func valid_point(data: Variant) -> bool:
    return (
        data is Dictionary
        and data.size() == 2
        and data.get("valid") is bool
        and valid_vector(data.get("position"))
    )


func validate_damage(data: Variant) -> bool:
    if not data is Dictionary or data.size() != 6:
        return false
    if not valid_float(data.get("integrity"), 0.0, 100.0):
        return false
    if not data.get("destroyed") is bool or data["destroyed"] != (data["integrity"] == 0.0):
        return false
    if not data.get("motor_health") is Array or data["motor_health"].size() != 4:
        return false
    for health in data["motor_health"]:
        if not valid_float(health, 0.0, 100.0):
            return false
        if data["destroyed"] and health != 0.0:
            return false
    if not valid_float(data.get("last_impact"), 0.0, INF):
        return false
    if not data.get("impact_count") is int or data["impact_count"] < 0:
        return false
    return valid_float(data.get("impact_cooldown"), 0.0, 0.35)


func validate_save_state(data: Dictionary) -> bool:
    if data.size() != 13:
        return false
    if not data.get("version") is int or data["version"] != SNAPSHOT_VERSION:
        return false
    if not data.get("location") is String or data["location"] not in ["stored", "landed", "supported", "wreck"]:
        return false
    if not valid_vector(data.get("position")) or not valid_basis(data.get("basis")):
        return false
    if not data.get("flight_mode") is int or data["flight_mode"] not in [Drone.FlightMode.NORMAL, Drone.FlightMode.SPORT]:
        return false
    if not valid_float(data.get("battery_wh"), 0.0, Battery.CAPACITY_WH):
        return false
    if not valid_float(data.get("flight_time"), 0.0, INF):
        return false
    if not data.get("charging") is bool:
        return false
    if data["charging"] and data["location"] != "stored":
        return false
    if not valid_float(data.get("status_elapsed"), 0.0, 0.1):
        return false
    if not valid_float(data.get("charging_elapsed"), 0.0, 1.0):
        return false
    if not data["charging"] and data["charging_elapsed"] != 0.0:
        return false
    if not validate_damage(data.get("damage")):
        return false
    if data["location"] != "stored":
        if data["damage"]["destroyed"] != (data["location"] == "wreck"):
            return false
    if data["location"] == "landed" and decode_vector(data["basis"], 3).dot(Vector3.UP) < 0.95:
        return false
    return valid_point(data.get("launch")) and valid_point(data.get("home"))


func restore_save_state(data: Dictionary) -> bool:
    return restore_aircraft_state(data, false)


func restore_aircraft_state(data: Dictionary, include_maintenance: bool) -> bool:
    # Registry first captures every live system for rollback. Restoring
    # only from equally stable states also keeps rollback deterministic.
    if not can_capture(include_maintenance) or not validate_save_state(data):
        return false
    if data["charging"] and not telemetry.drone_status_enabled:
        return false

    var pose := Transform3D(
        Basis(decode_vector(data["basis"]), decode_vector(data["basis"], 3), decode_vector(data["basis"], 6)),
        decode_vector(data["position"])
    )
    var damage: Dictionary = data["damage"]
    var is_stored: bool = data["location"] == "stored"
    var destroyed: bool = damage["destroyed"]
    var layer: int = drone.saved_collision_layer if drone.stored else drone.collision_layer
    var mask: int = drone.saved_collision_mask if drone.stored else drone.collision_mask

    # Clear transient flight commands. No gameplay transition signal is
    # emitted, and no control input can arm the restored aircraft.
    drone.set_controls_enabled(false)
    drone.clear_scrape_contact()
    drone.grid_pull_session.release()
    drone.return_to_home.cancel()
    drone.rth_navigation.reset()
    drone.flight_maneuvers.reset()
    drone.grid_pull_command = Vector3.ZERO
    drone.desired_velocity = Vector3.ZERO
    drone.grid_previous_velocity = Vector3.ZERO
    drone.motor_response = Vector3.ZERO
    drone.requested_acceleration = Vector3.ZERO
    drone.desired_vertical_velocity = 0.0
    drone.vertical_command_active = false
    drone.audio_lift_load = 0.0
    drone.audio_horizontal_load = 0.0
    drone.damage_flight_phase = 0.0
    drone.reset_requested = false
    drone.recovery_requested = false
    drone.recovery_blocked = false
    drone.previous_audio_contact_id = 0
    drone.previous_audio_impulse = 0.0
    drone.last_contact_audio_ms = -10000
    drone.altitude_ground_valid = false
    drone.altitude_sample_elapsed = drone.ALTITUDE_SAMPLE_INTERVAL
    drone.rth_vertical_elapsed = 0.2
    drone.rth_vertical_allowed = true

    # Freeze while relocating, then restore the natural collision state.
    drone.freeze = true
    drone.collision_layer = 0
    drone.collision_mask = 0
    drone.global_transform = pose
    drone.linear_velocity = Vector3.ZERO
    drone.angular_velocity = Vector3.ZERO
    drone.target_altitude = pose.origin.y
    drone.saved_collision_layer = layer
    drone.saved_collision_mask = mask
    drone.stored = is_stored
    drone.charging_connected = data["charging"]
    drone.repair_in_progress = false

    drone.damage_system.integrity = damage["integrity"]
    drone.damage_system.destroyed = destroyed
    drone.damage_system.motor_health.assign(damage["motor_health"])
    drone.damage_system.last_impact = damage["last_impact"]
    drone.damage_system.impact_count = damage["impact_count"]
    drone.damage_system.impact_cooldown = damage["impact_cooldown"]

    drone.aircraft_state.current = AircraftState.State.DESTROYED if destroyed else AircraftState.State.DISARMED
    drone.flight_mode = Drone.FlightMode.SPORT if data["flight_mode"] == Drone.FlightMode.SPORT else Drone.FlightMode.NORMAL
    drone.has_launch_position = data["launch"]["valid"]
    drone.last_launch_position = decode_vector(data["launch"]["position"])
    drone.return_to_home.home_valid = data["home"]["valid"]
    drone.return_to_home.home = decode_vector(data["home"]["position"])
    drone.return_to_home.reason = ""
    drone.return_to_home.phase = ReturnToHome.Phase.IDLE
    drone.return_to_home.signal_loss_elapsed = 0.0
    drone.return_to_home.signal_recovery_elapsed = 0.0
    drone.return_to_home.signal_lost = false

    var battery := telemetry.battery
    battery.remaining_wh = data["battery_wh"]
    battery.percentage = battery.remaining_wh / Battery.CAPACITY_WH * 100.0
    battery.power_w = 0.0
    battery.estimated_minutes = battery.remaining_wh / Battery.HOVER_POWER_W * 60.0
    drone.set_battery_percentage(battery.percentage)
    drone.battery_cutoff_applied = drone.battery_failsafe.exhausted()
    telemetry.flight_time = data["flight_time"]
    telemetry.status_elapsed = data["status_elapsed"]
    telemetry.charging_elapsed = data["charging_elapsed"]
    telemetry.charging_complete_reported = drone.charging_connected and battery.percentage >= 100.0
    telemetry.signal_elapsed = 0.0
    telemetry.speed_kmh = 0.0
    telemetry.vertical_speed = 0.0
    telemetry.altitude = maxf(0.0, pose.origin.y)
    telemetry.heading = fposmod(-rad_to_deg(pose.basis.get_euler().y), 360.0)
    telemetry.pitch = rad_to_deg(pose.basis.get_euler().x)
    telemetry.roll = rad_to_deg(pose.basis.get_euler().z)
    telemetry.battery_warning_previous = drone.battery_failsafe.warning()

    # Synchronize the existing object (never create or destroy a drone).
    inventory.stored_drone = drone if is_stored else null
    inventory.drone_selected = false
    drone.crash_effects.repair()
    drone.drone_visual.repair_visual()
    drone.drone_visual.update_damage(damage["integrity"], drone.damage_system.motor_health, false)
    drone.crash_effects.update_motors(drone.damage_system.motor_health)

    # These support flags describe the saved resting state. The next
    # physics step samples the actual ground again.
    drone.grounded = data["location"] == "landed"
    drone.recovery_supported = data["location"] == "supported" or data["location"] == "landed" or data["location"] == "wreck"
    drone.wreck_supported = data["location"] == "wreck"
    drone.wreck_rest_time = drone.WRECK_REST_REQUIRED if drone.wreck_supported else 0.0
    drone.can_sleep = true

    if is_stored:
        drone.hide()
    else:
        drone.collision_layer = layer
        drone.collision_mask = mask
        drone.show()
        drone.freeze = false
        drone.sleeping = false

    drone.reset_physics_interpolation()
    return true
