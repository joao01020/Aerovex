extends RefCounted
## Gesture state machine, ticked by the existing drone physics controller.
enum Mode { NONE, WALL_CLIMB, POWER_DIVE }

const STROKE_THRESHOLD := 0.80
const NEUTRAL_THRESHOLD := 0.20
const STEP_WINDOW := 0.45
const COOLDOWN := 1.0
const MIN_FORWARD_SPEED := 3.0
const MAX_DURATION := 12.0
const CLIMB_ANGLE := 65.0
const DIVE_ANGLE := 70.0
const MANEUVER_BRAKING := 16.0

var mode: Mode = Mode.NONE
var blend: float = 0.0
var visual_mode: Mode = Mode.NONE
var forward_heading := Vector3.FORWARD
var _clock: float = 0.0
var _deadline: float = -1.0
var _cooldown_until: float = 0.0
var _active_since: float = 0.0
var _pitch_zone: int = 0
var _climb_first: bool = false
var _climb_neutral: bool = false
var _dive_step: int = 0
var _was_down: bool = false
var _hardware_required: bool = false
var _was_hardware_connected: bool = false


func reset() -> void:
    mode = Mode.NONE
    visual_mode = Mode.NONE
    blend = 0.0
    _deadline = -1.0
    _cooldown_until = 0.0
    _pitch_zone = 0
    _was_down = false
    _hardware_required = false
    _was_hardware_connected = false
    _clear_gesture()


func _clear_gesture() -> void:
    _climb_first = false
    _climb_neutral = false
    _dive_step = 0
    _deadline = -1.0


func _start(next: Mode, hardware_gesture: bool) -> void:
    mode = next
    visual_mode = next
    _active_since = _clock
    _hardware_required = hardware_gesture
    _clear_gesture()


func _finish() -> void:
    mode = Mode.NONE
    _cooldown_until = _clock + COOLDOWN
    _hardware_required = false
    _clear_gesture()


func update(delta: float, enabled: bool, pitch: float, throttle: float,
        forward_speed: float, heading: Vector3, hardware_connected: bool,
        hardware_gesture: bool, altitude: float, lower: float, upper: float) -> void:
    if not enabled:
        reset()
        return

    _clock += maxf(delta, 0.0)
    if heading.length_squared() > 0.04:
        forward_heading = heading.normalized()

    if _was_hardware_connected and not hardware_connected:
        _clear_gesture()
        if _hardware_required:
            _finish()
    _was_hardware_connected = hardware_connected

    var old_zone := _pitch_zone
    if pitch >= STROKE_THRESHOLD:
        _pitch_zone = 1 # Forward
    elif pitch <= -STROKE_THRESHOLD:
        _pitch_zone = -1 # Back
    elif absf(pitch) <= NEUTRAL_THRESHOLD:
        _pitch_zone = 0

    var entered := old_zone != _pitch_zone
    var down := throttle <= -STROKE_THRESHOLD
    var down_started := down and not _was_down
    _was_down = down

    if mode != Mode.NONE:
        var timed_out := _clock - _active_since >= MAX_DURATION
        var cancelled := timed_out
        if mode == Mode.WALL_CLIMB:
            cancelled = cancelled or throttle < -0.45 or altitude >= upper - 0.5
        else:
            cancelled = cancelled or throttle > -0.45 or altitude <= lower + 0.5
        if cancelled:
            _finish()
    elif _clock >= _cooldown_until:
        if _clock > _deadline:
            _clear_gesture()
        if down:
            _climb_first = false
            _climb_neutral = false
            # Forward, back, forward, back with descent held.
            if entered or (down_started and _pitch_zone == 1):
                if _pitch_zone != 0:
                    var expected := 1 if _dive_step % 2 == 0 else -1
                    if _pitch_zone == expected:
                        _dive_step += 1
                        _deadline = _clock + STEP_WINDOW
                        if _dive_step == 4 and altitude > lower + 0.5:
                            _start(Mode.POWER_DIVE, hardware_gesture)
                    else:
                        _dive_step = 1 if _pitch_zone == 1 else 0
                        _deadline = _clock + STEP_WINDOW
        else:
            _dive_step = 0
            if entered and _pitch_zone == 0 and _climb_first:
                _climb_neutral = true
            elif entered and _pitch_zone == 1:
                _climb_first = false
                _climb_neutral = false
            elif entered and _pitch_zone == -1:
                if _climb_first and _climb_neutral and altitude < upper - 0.5:
                    _start(Mode.WALL_CLIMB, hardware_gesture)
                elif forward_speed >= MIN_FORWARD_SPEED and throttle >= -0.20:
                    _climb_first = true
                    _climb_neutral = false
                    _deadline = _clock + STEP_WINDOW

    var target_blend := 0.0 if mode == Mode.NONE else 1.0
    blend = move_toward(blend, target_blend, delta * 3.5)
    if mode == Mode.NONE and blend <= 0.0:
        visual_mode = Mode.NONE


func vertical_input(raw: float) -> float:
    if mode == Mode.WALL_CLIMB:
        # Auto-climb on neutral stick; positive input sets climb power.
        return clampf(raw, 0.2, 1.0) if raw > 0.05 else 1.0
    if mode == Mode.POWER_DIVE:
        return clampf(raw, -1.0, -0.45)
    return raw


func braking_acceleration(velocity: Vector3, delta: float) -> Vector3:
    # No target backwards velocity. Bound the correction to one tick of momentum.
    var horizontal := Vector3(velocity.x, 0.0, velocity.z)
    return (-horizontal / maxf(delta, 0.001)).limit_length(MANEUVER_BRAKING)


func target_up(normal_up: Vector3) -> Vector3:
    if visual_mode == Mode.NONE or blend <= 0.0:
        return normal_up
    var angle := deg_to_rad(CLIMB_ANGLE if visual_mode == Mode.WALL_CLIMB else DIVE_ANGLE)
    var direction := -forward_heading if visual_mode == Mode.WALL_CLIMB else forward_heading
    var special_up := (Vector3.UP * cos(angle) + direction * sin(angle)).normalized()
    return normal_up.slerp(special_up, blend).normalized()
