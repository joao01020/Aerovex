extends RefCounted
## One active cable per drone; invoked from the existing contact loop only.
## Short grace keeps contact continuous when the flexible collider moves.

const SAMPLE_INTERVAL := 0.075
const CONTACT_GRACE := 0.32
const MAX_GAP := 1.8
const MIN_EFFORT := 0.06

var cable: StaticBody3D
var direction: Vector3 = Vector3.ZERO
var _last_contact := Vector3.ZERO
var _missing_time: float = 0.0
var _sample_time: float = 0.0
var _effort_time: float = 0.0
var _peak_speed: float = 0.0


func is_valid_cable(value: StaticBody3D) -> bool:
    return is_instance_valid(value) and not bool(value.get("disabled")) and is_instance_valid(value.get("grid"))


func active_cable() -> StaticBody3D:
    if is_valid_cable(cable):
        return cable
    return null


func release() -> void:
    if is_valid_cable(cable):
        var grid: Node3D = cable.get("grid")
        grid.call_deferred("end_cable_pull", int(cable.get("element_id")))
    clear()


func clear() -> void:
    cable = null
    direction = Vector3.ZERO
    _missing_time = 0.0
    _sample_time = 0.0
    _effort_time = 0.0
    _peak_speed = 0.0


func update(candidate: StaticBody3D, contact_point: Vector3, contact_speed: float,
        contact_motion: Vector3, command: Vector3, drone_position: Vector3,
        velocity: Vector3, step: float) -> void:
    if not is_valid_cable(cable):
        clear()
    var dt := clampf(step, 0.0, 0.1)
    var started := false
    if cable == null:
        if not is_valid_cable(candidate):
            return
        var toward := contact_point - drone_position
        if toward.length_squared() > 0.001:
            toward = toward.normalized()
        var push := Vector3.ZERO
        if command.length_squared() > 0.01 and command.dot(toward) > MIN_EFFORT:
            push = command.normalized()
        elif contact_motion.length_squared() > 0.04 and contact_motion.dot(toward) > 0.05:
            push = contact_motion.normalized()
        elif contact_speed >= 2.0 and command.length_squared() < 0.01:
            push = toward
        if push.length_squared() < 0.01:
            return
        cable = candidate
        direction = push
        _last_contact = contact_point
        started = true

    if candidate == cable:
        _missing_time = 0.0
        _last_contact = contact_point
        _peak_speed = maxf(_peak_speed, maxf(contact_speed, 0.0))
    else:
        _missing_time += dt

    var effort := clampf(command.dot(direction), 0.0, 1.0)
    var forward_speed := maxf(velocity.dot(direction), 0.0)
    # Reversing releases immediately. Proximity alone cannot start a pull.
    if not started and (command.dot(direction) < -0.1 or
            (_missing_time > CONTACT_GRACE or drone_position.distance_to(_last_contact) > MAX_GAP) or
            (effort < MIN_EFFORT and forward_speed < 0.45)):
        release()
        return

    _sample_time += dt
    _effort_time += effort * dt
    if not started and _sample_time < SAMPLE_INTERVAL:
        return
    var grid: Node3D = cable.get("grid")
    var average_effort := _effort_time / maxf(_sample_time, 0.001)
    grid.call_deferred("receive_cable_pull", int(cable.get("element_id")), _peak_speed,
        _last_contact, direction, average_effort, _sample_time, started)
    _sample_time = 0.0
    _effort_time = 0.0
    _peak_speed = 0.0
