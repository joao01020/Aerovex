extends RefCounted

const CAPACITY_WH := 77.0
const HOVER_POWER_W := 185.0

var remaining_wh: float = CAPACITY_WH
var percentage: float = 100.0
var power_w: float = 0.0
var estimated_minutes: float = 25.0


func update(drone: RigidBody3D, delta: float) -> void:
    if bool(drone.get("stored")):
        power_w = 0.0
        return

    var motor_power := float(
        drone.call("get_audio_motor_power")
    )

    if motor_power <= 0.001:
        power_w = 0.8

    elif not bool(drone.call("is_flying")):
        power_w = 12.0

    else:
        var velocity := drone.linear_velocity

        var horizontal := Vector2(
            velocity.x, velocity.z
        ).length()

        var lift_load := clampf(
            float(drone.get("audio_lift_load")),
            0.0, 1.0
        )

        var horizontal_load := clampf(
            float(drone.get("audio_horizontal_load")),
            0.0, 1.0
        )

        var speed_ratio := clampf(
            horizontal / 41.6667, 0.0, 1.0
        )

        var climb_ratio := clampf(
            velocity.y / 18.0, 0.0, 1.0
        )

        var consumption := (
            1.0
            + speed_ratio * speed_ratio * 0.65
            + climb_ratio * 0.75
            + horizontal_load * 0.20
            + maxf(lift_load - 0.4, 0.0) * 0.35
        )

        var damage = drone.get("damage_system")
        var efficiency := 1.0

        if is_instance_valid(damage):
            efficiency += (
                1.0 - clampf(
                    float(damage.get("integrity")) / 100.0,
                    0.0, 1.0
                )
            ) * 0.25

        power_w = HOVER_POWER_W * consumption * efficiency

    remaining_wh = maxf(
        0.0,
        remaining_wh - power_w * delta / 3600.0
    )

    percentage = remaining_wh / CAPACITY_WH * 100.0

    estimated_minutes = (
        remaining_wh / maxf(power_w, 0.1)
    ) * 60.0


func recharge() -> void:
    remaining_wh = CAPACITY_WH
    percentage = 100.0


func charge_for_seconds(seconds: float) -> void:
    var remaining_time := maxf(seconds, 0.0)

    for band in [
        Vector2(20.0, 0.30),
        Vector2(80.0, 0.50),
        Vector2(95.0, 0.25),
        Vector2(100.0, 0.10)
    ]:
        if remaining_time <= 0.0:
            break

        if percentage >= band.x:
            continue

        var needed: float = (
            band.x - percentage
        ) / band.y

        var duration := minf(
            remaining_time, needed
        )

        percentage = minf(
            band.x,
            percentage + duration * band.y
        )

        remaining_time -= duration

    percentage = clampf(
        percentage, 0.0, 100.0
    )

    remaining_wh = (
        CAPACITY_WH * percentage / 100.0
    )

    power_w = 0.0
