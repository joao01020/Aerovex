extends "res://scripts/environment/props/network_device.gd"

@export var network_name: String = "AERONET-OFFICE"
@export var signal_range: float = 35.0

const WIDTH: float = 0.28
const HEIGHT: float = 0.045
const DEPTH: float = 0.19


func _init() -> void:
    device_id = "router-001"


func get_device_type() -> String:
    return "wifi_router"


func build_device() -> void:
    create_body()
    create_antennas()
    create_ports()
    create_ventilation()
    create_indicators()

    create_collision(
        Vector3(0, 0.03, 0),
        Vector3(WIDTH, 0.06, DEPTH)
    )


func create_body() -> void:
    box(
        Vector3(0, 0.03, 0),
        Vector3(WIDTH, HEIGHT, DEPTH),
        DARK
    )

    box(
        Vector3(0, 0.055, 0),
        Vector3(0.27, 0.008, 0.18),
        METAL
    )

    for x in [-0.11, 0.11]:
        for z in [-0.07, 0.07]:
            box(
                Vector3(x, 0.005, z),
                Vector3(0.025, 0.01, 0.025),
                DARK
            )


func create_antennas() -> void:
    for x in [-0.115, -0.04, 0.04, 0.115]:
        box(
            Vector3(x, 0.045, 0.083),
            Vector3(0.022, 0.035, 0.022),
            METAL
        )

        box(
            Vector3(x, 0.14, 0.083),
            Vector3(0.014, 0.18, 0.014),
            DARK
        )

        box(
            Vector3(x, 0.235, 0.083),
            Vector3(0.012, 0.012, 0.012),
            METAL
        )


func create_ports() -> void:
    for index in range(5):
        var x := -0.085 + float(index) * 0.038

        var color := (
            BLUE if index == 0 else SILVER
        )

        box(
            Vector3(x, 0.032, 0.096),
            Vector3(0.028, 0.022, 0.008),
            color
        )

        box(
            Vector3(x, 0.032, 0.101),
            Vector3(0.020, 0.015, 0.004),
            DARK
        )

        for pin in range(6):
            box(
                Vector3(
                    x - 0.0075 + float(pin) * 0.003,
                    0.026,
                    0.104
                ),
                Vector3(0.0015, 0.003, 0.002),
                Color("#c4a65a")
            )


func create_ventilation() -> void:
    for index in range(16):
        box(
            Vector3(
                -0.105 + float(index) * 0.014,
                0.060,
                0.015
            ),
            Vector3(0.005, 0.003, 0.09),
            DARK
        )


func create_indicators() -> void:
    for index in range(7):
        create_led(
            Vector3(
                -0.09 + float(index) * 0.03,
                0.035,
                -0.097
            ),
            BLUE if index == 1 else GREEN
        )


func get_signal_strength(distance: float) -> float:
    if not powered:
        return 0.0

    if not is_finite(distance):
        return 0.0

    if not is_finite(signal_range) or signal_range <= 0.0:
        return 0.0

    return clampf(
        1.0 - maxf(distance, 0.0) / signal_range,
        0.0,
        1.0
    )


func get_device_information() -> Dictionary:
    var information := super.get_device_information()

    information["network_name"] = network_name
    information["signal_range"] = signal_range

    return information
