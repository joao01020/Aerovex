extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

enum Phase {
    IDLE,
    CLIMB,
    RETURN,
    LAND
}

const RETURN_SPEED := 60.0 / 3.6
const RETURN_HEIGHT := 45.0
const RESERVE := 5.0
const CAPACITY_WH := 77.0
const CRUISE_POWER_W := 250.0

var enabled := false

var reason := ""
var signal_loss_elapsed := 0.0
var signal_recovery_elapsed := 0.0
var signal_lost := false
var phase := Phase.IDLE

var home := Vector3.ZERO
var home_valid := false
var cruise_altitude := 0.0


func register_home(position: Vector3) -> void:
    home = position
    home_valid = true
    phase = Phase.IDLE
    reason = ""
    signal_loss_elapsed = 0.0
    signal_recovery_elapsed = 0.0
    signal_lost = false

    if enabled:
        print("[RTH] Home registered: ", home)


func active() -> bool:
    return enabled and phase != Phase.IDLE


func distance_to_home(position: Vector3) -> float:
    return Vector2(
        position.x - home.x,
        position.z - home.z
    ).length()


func required_percentage(
    position: Vector3,
    speed_limit: float
) -> float:
    var speed := maxf(
        1.0,
        minf(RETURN_SPEED, speed_limit)
    )

    var travel_time := distance_to_home(position) / speed

    var climb_time := maxf(
        0.0,
        home.y + RETURN_HEIGHT - position.y
    ) / 3.0

    var landing_time := (
        maxf(
            position.y - home.y,
            RETURN_HEIGHT
        ) / 1.5
    )

    var energy := (
        (travel_time + climb_time + landing_time)
        * CRUISE_POWER_W / 3600.0
    )

    return RESERVE + (
        energy / CAPACITY_WH * 100.0 * 1.3
    )


func evaluate(
    position: Vector3,
    percentage: float,
    ceiling: float,
    speed_limit: float
) -> void:
    if not enabled or not home_valid:
        return

    if percentage <= RESERVE:
        cancel()
        return

    if active():
        return

    var required := required_percentage(
        position, speed_limit
    )

    if percentage <= maxf(15.0, required + 2.0):
        cruise_altitude = minf(
            ceiling - 2.0,
            maxf(
                position.y,
                home.y + RETURN_HEIGHT
            )
        )

        reason = "BATTERY"
        phase = Phase.CLIMB

        print(
            "[RTH] Automatic return started",
            " | Distance: ", distance_to_home(position),
            " | Battery: ", percentage,
            " | Required: ", required
        )


func cancel() -> void:
    if phase != Phase.IDLE:
        phase = Phase.IDLE
        print("[RTH] Return ended")


func get_status() -> String:
    match phase:
        Phase.CLIMB:
            return "RTH: AJUSTANDO ALTITUDE"
        Phase.RETURN:
            return "RTH: RETORNANDO"
        Phase.LAND:
            return "RTH: POUSANDO"

    return ""


func get_command(
    position: Vector3,
    yaw: float,
    speed_limit: float,
    climb_limit: float,
    descent_limit: float,
    ceiling: float
) -> Vector3:
    var offset := home - position
    offset.y = 0.0

    var distance := offset.length()

    var horizontal := Vector3.ZERO
    var vertical := 0.0

    var safe_altitude := minf(
        cruise_altitude,
        ceiling - 2.0
    )

    match phase:
        Phase.CLIMB:
            if position.y >= safe_altitude - 1.0:
                phase = Phase.RETURN
                print("[RTH] Returning to home")
            else:
                vertical = clampf(
                    (safe_altitude - position.y)
                    / maxf(climb_limit, 0.1),
                    0.0, 0.6
                )

        Phase.RETURN:
            if distance <= 1.0:
                phase = Phase.LAND
                print("[RTH] Landing")
            else:
                var speed := minf(
                    RETURN_SPEED,
                    speed_limit
                )

                speed = minf(speed, distance * 0.7)

                var world_direction := offset.normalized()

                horizontal = (
                    Basis(Vector3.UP, yaw).inverse()
                    * world_direction
                    * speed / maxf(speed_limit, 0.1)
                )

                var error := safe_altitude - position.y

                if error > 0.5:
                    vertical = clampf(
                        error / maxf(climb_limit, 0.1),
                        0.0, 0.5
                    )
                elif error < -0.5:
                    vertical = clampf(
                        error / maxf(descent_limit, 0.1),
                        -0.3, 0.0
                    )

        Phase.LAND:
            horizontal = (
                Basis(Vector3.UP, yaw).inverse()
                * offset * 0.5
                / maxf(speed_limit, 0.1)
            ).limit_length(0.25)

            var height := position.y - home.y

            var descent := clampf(
                height * 0.3,
                0.5, 2.0
            )

            vertical = -descent / maxf(
                descent_limit, 0.1
            )

    return Vector3(
        horizontal.x,
        vertical,
        horizontal.z
    )


func request_return(
    position: Vector3,
    ceiling: float,
    cause: String
) -> bool:
    if not enabled or not home_valid:
        return false

    if active():
        return false

    reason = cause

    cruise_altitude = minf(
        ceiling - 2.0,
        maxf(position.y, home.y + RETURN_HEIGHT)
    )

    phase = Phase.CLIMB

    print("[RTH] Requested: ", reason)

    return true


func update_signal(
    bars: int,
    delta: float
) -> void:
    if bars == 0:
        signal_recovery_elapsed = 0.0
        signal_loss_elapsed += delta

        if signal_loss_elapsed >= (
            5.0 if AerovexFeatures.enabled("drone-radio-range-v2")
            else 3.0
        ):
            signal_lost = true

    elif bars >= 2:
        signal_loss_elapsed = 0.0
        signal_recovery_elapsed += delta

        if signal_recovery_elapsed >= 2.0:
            signal_lost = false

    else:
        signal_loss_elapsed = 0.0
        signal_recovery_elapsed = 0.0
