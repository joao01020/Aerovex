extends Node

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

@export var drone: RigidBody3D

var speed_kmh: float = 0.0
var altitude: float = 0.0
var vertical_speed: float = 0.0
var heading: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0
var flight_time: float = 0.0

const DroneBattery = preload(
    "res://scripts/aircraft/drone_battery.gd"
)

const DroneSignal = preload(
    "res://scripts/aircraft/drone_signal.gd"
)

const DroneStatusHUD = preload(
    "res://scripts/ui/drone_status_hud.gd"
)

var battery := DroneBattery.new()
var radio_signal := DroneSignal.new()

var status_hud: Control
var status_layer: CanvasLayer

var drone_status_enabled := false
var status_elapsed := 0.0

var charging_elapsed := 0.0
var charging_complete_reported := false

var battery_warning_previous := ""
var battery_alert_player: AudioStreamPlayer

var signal_elapsed := 0.0


func _ready() -> void:
    drone_status_enabled = (
        AerovexFeatures.enabled("drone-telemetry")
    )

    if not drone_status_enabled:
        return

    configure_battery_test()
    create_battery_alert()

    status_layer = CanvasLayer.new()
    status_layer.name = "DroneStatusLayer"
    status_layer.layer = 5

    add_child(status_layer)

    status_hud = DroneStatusHUD.new()
    status_hud.name = "DroneStatusHUD"

    status_layer.add_child(status_hud)
    status_hud.hide()

    print("[DroneTelemetry] Dynamic battery enabled")
    print("[DroneTelemetry] Radio signal enabled")
    print("[DroneTelemetry] Compact HUD enabled")


func _physics_process(delta: float) -> void:
    if not is_instance_valid(drone):
        return

    if drone_status_enabled:
        update_drone_status(delta)

    var velocity := drone.linear_velocity

    speed_kmh = Vector2(
        velocity.x,
        velocity.z
    ).length() * 3.6

    altitude = maxf(0.0, drone.global_position.y)
    vertical_speed = velocity.y

    heading = fposmod(
        -rad_to_deg(drone.global_rotation.y),
        360.0
    )

    pitch = rad_to_deg(drone.global_rotation.x)
    roll = rad_to_deg(drone.global_rotation.z)

    if drone.get("grounded") and not drone.call("is_flying"):
        if speed_kmh < 0.3:
            speed_kmh = 0.0

        if absf(vertical_speed) < 0.15:
            vertical_speed = 0.0

        if absf(pitch) < 0.5:
            pitch = 0.0

        if absf(roll) < 0.5:
            roll = 0.0

    if drone.call("is_flying"):
        flight_time += delta

func get_cardinal_direction() -> String:
    var directions := [
        "N", "NE", "E", "SE",
        "S", "SW", "W", "NW"
    ]

    var index := int(round(heading / 45.0)) % 8

    return directions[index]

func get_flight_mode() -> String:
    if not is_instance_valid(drone):
        return "OFFLINE"

    if drone.has_method("get_flight_mode"):
        return str(drone.call("get_flight_mode"))

    return "UNKNOWN"


func update_drone_status(delta: float) -> void:
    status_elapsed += delta
    signal_elapsed += delta

    if status_elapsed < 0.1:
        return

    if bool(drone.get("charging_connected")):
        if bool(drone.get("stored")):
            charging_elapsed += status_elapsed

            if charging_elapsed >= 1.0:
                advance_drone_charging(charging_elapsed)
                charging_elapsed = 0.0
        else:
            drone.set("charging_connected", false)
            charging_elapsed = 0.0
    else:
        charging_elapsed = 0.0
        battery.update(drone, status_elapsed)

    drone.call(
        "set_battery_percentage",
        battery.percentage
    )

    update_battery_warning()

    status_elapsed = 0.0

    var world := get_parent()

    if signal_elapsed >= 0.25:
        var operator := world.get_node_or_null(
            "Player"
        ) as Node3D

        radio_signal.update(
            operator,
            drone,
            signal_elapsed
        )

        if is_instance_valid(operator):
            drone.call(
                "update_rth_radio_signal",
                radio_signal.bars,
                signal_elapsed
            )

        signal_elapsed = 0.0

    var camera := get_viewport().get_camera_3d()

    var fpv := drone.get_node_or_null("FPVCamera")
    var third_person := world.get_node_or_null("Camera")

    var drone_view := (
        camera != null
        and (
            camera == fpv
            or camera == third_person
        )
        and not bool(drone.get("stored"))
    )

    status_hud.visible = drone_view

    if not drone_view:
        return

    var camera_type := "FPV" if camera == fpv else "TPS"

    status_hud.call(
        "update_status",
        camera_type,
        radio_signal.bars,
        battery.percentage
    )


func configure_battery_test() -> void:
    if not OS.is_debug_build():
        return

    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("--test-drone-battery="):
            var value := argument.get_slice("=", 1)

            if not value.is_valid_float():
                continue

            battery.percentage = clampf(
                value.to_float(), 0.0, 100.0
            )

            battery.remaining_wh = (
                battery.CAPACITY_WH
                * battery.percentage / 100.0
            )

            if is_instance_valid(drone):
                drone.call(
                    "set_battery_percentage",
                    battery.percentage
                )

            print(
                "[BatteryTest] Initial charge: ",
                battery.percentage
            )


func create_battery_alert() -> void:
    var sample_rate := 22050
    var duration := 0.22
    var sample_count := int(sample_rate * duration)

    var data := PackedByteArray()
    data.resize(sample_count * 2)

    for index in range(sample_count):
        var time := float(index) / float(sample_rate)

        var envelope := (
            smoothstep(0.0, 0.015, time)
            * (1.0 - smoothstep(
                duration - 0.04, duration, time
            ))
        )

        var sample := int(
            sin(TAU * 880.0 * time)
            * envelope * 10000.0
        )

        data.encode_s16(index * 2, sample)

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = data

    battery_alert_player = AudioStreamPlayer.new()
    battery_alert_player.name = "BatteryAlert"
    battery_alert_player.stream = stream
    battery_alert_player.volume_db = -12.0

    add_child(battery_alert_player)


func update_battery_warning() -> void:
    var warning := str(
        drone.call("get_battery_warning")
    )

    if is_instance_valid(status_hud):
        status_hud.call(
            "set_battery_warning", warning
        )

    if warning == battery_warning_previous:
        return

    battery_warning_previous = warning

    if warning.is_empty():
        return

    print(
        "[BatteryFailsafe] ", warning,
        " | Charge: ",
        snappedf(battery.percentage, 0.1)
    )

    if (
        is_instance_valid(battery_alert_player)
        and not bool(drone.get("stored"))
    ):
        battery_alert_player.play()


func advance_drone_charging(seconds: float) -> void:
    if not drone_status_enabled:
        return

    if not is_instance_valid(drone):
        return

    if not bool(drone.get("charging_connected")):
        return

    if not bool(drone.get("stored")):
        return

    battery.charge_for_seconds(seconds)

    drone.call(
        "set_battery_percentage",
        battery.percentage
    )

    if battery.percentage >= 100.0:
        if not charging_complete_reported:
            charging_complete_reported = true
            print("[DroneCharging] Charge complete")
    else:
        charging_complete_reported = false


func get_charging_percentage() -> float:
    return battery.percentage
