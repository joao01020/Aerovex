extends RefCounted

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const MAX_POSITION := 100000.0
const MAX_NIGHT := 2147483647

var player
var atmosphere
var sleep_service


func _init(
    player_node: CharacterBody3D,
    atmosphere_node: Node,
    sleep_node: Node
) -> void:
    player = player_node
    atmosphere = atmosphere_node
    sleep_service = sleep_node


func dependencies_available() -> bool:
    return (
        is_instance_valid(player)
        and is_instance_valid(atmosphere)
        and is_instance_valid(sleep_service)
        and is_instance_valid(player.head)
        and is_instance_valid(player.fatigue)
        and is_instance_valid(sleep_service.night_cycle)
        and player.is_inside_tree()
    )


func can_capture() -> bool:
    if not dependencies_available():
        return false

    return (
        not sleep_service.sleeping
        and not sleep_service.forced_rest
        and not sleep_service.dawn_pending
        and not sleep_service.fatigue_return_requested
        and not atmosphere.time_paused
    )


func export_save_state() -> Dictionary:
    if not can_capture():
        return {}

    var position: Vector3 = player.global_position

    return {
        "position": [
            float(position.x),
            float(position.y),
            float(position.z)
        ],
        "yaw": float(player.rotation.y),
        "pitch": float(player.head.rotation.x),
        "hour": float(atmosphere.current_hour),
        "night": int(
            sleep_service.night_cycle.get_current_night()
        ),
        "rest_quality": float(player.fatigue.rest_quality),
        "last_warned_stage": int(player.last_warned_stage)
    }


func valid_float(
    value: Variant,
    minimum: float,
    maximum: float
) -> bool:
    return (
        value is float
        and is_finite(value)
        and value >= minimum
        and value <= maximum
    )


func validate_save_state(data: Dictionary) -> bool:
    if not Validator.is_supported(data):
        return false

    if data.size() != 7:
        return false

    var position: Variant = data.get("position")

    if not position is Array or position.size() != 3:
        return false

    for coordinate in position:
        if not valid_float(
            coordinate,
            -MAX_POSITION,
            MAX_POSITION
        ):
            return false

    if not valid_float(data.get("yaw"), -TAU, TAU):
        return false

    if not valid_float(
        data.get("pitch"),
        -PI * 0.5,
        PI * 0.5
    ):
        return false

    var hour: Variant = data.get("hour")

    if not valid_float(hour, 0.0, 24.0):
        return false

    if hour >= 24.0:
        return false

    var night: Variant = data.get("night")

    if not night is int:
        return false

    if night < 1 or night > MAX_NIGHT:
        return false

    if not valid_float(
        data.get("rest_quality"), 0.0, 1.0
    ):
        return false

    var warned: Variant = data.get("last_warned_stage")

    if not warned is int:
        return false

    if warned < 0 or warned > 5:
        return false

    return true


func restore_save_state(data: Dictionary) -> bool:
    if not can_capture():
        return false

    if not validate_save_state(data):
        return false

    if not sleep_service.night_cycle.restore_night(
        data["night"]
    ):
        return false

    atmosphere.current_hour = data["hour"]
    atmosphere.last_clock_tick = 0
    atmosphere.update_timer = 0.0

    var position: Array = data["position"]

    player.global_position = Vector3(
        position[0],
        position[1],
        position[2]
    )

    player.rotation.y = data["yaw"]
    player.head.rotation.x = data["pitch"]

    player.velocity = Vector3.ZERO
    player.reset_physics_interpolation()

    player.fatigue.rest_quality = data["rest_quality"]
    player.fatigue.update(data["hour"])

    player.last_warned_stage = data["last_warned_stage"]

    if is_instance_valid(player.fatigue_warning_timer):
        player.fatigue_warning_timer.stop()

    if is_instance_valid(player.fatigue_warning_label):
        player.fatigue_warning_label.hide()

    # Refresh visuals without emitting progression signals.
    var previous_blocked: bool = (
        atmosphere.is_blocking_signals()
    )

    atmosphere.set_block_signals(true)
    atmosphere.update_atmosphere()
    atmosphere.set_block_signals(previous_blocked)

    return true
