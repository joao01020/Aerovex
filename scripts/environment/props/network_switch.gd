extends "res://scripts/environment/props/network_device.gd"

const PORT_COUNT: int = 24

var connected_ports: Dictionary = {}


func _init() -> void:
    device_id = "switch-001"


func get_device_type() -> String:
    return "network_switch"


func build_device() -> void:
    create_body()
    create_ports()
    create_ventilation()
    create_cables()

    create_collision(
        Vector3(0, 0.025, 0),
        Vector3(0.44, 0.05, 0.22)
    )


func create_body() -> void:
    box(
        Vector3(0, 0.025, 0),
        Vector3(0.44, 0.05, 0.22),
        METAL
    )

    box(
        Vector3(0, 0.025, -0.112),
        Vector3(0.43, 0.045, 0.008),
        DARK
    )

    for x in [-0.235, 0.235]:
        box(
            Vector3(x, 0.025, -0.105),
            Vector3(0.03, 0.045, 0.015),
            SILVER
        )

    create_led(
        Vector3(-0.205, 0.037, -0.118),
        GREEN
    )


func create_ports() -> void:
    for index in range(PORT_COUNT):
        var column := index % 12
        var row := floori(float(index) / 12.0)

        var x := -0.165 + float(column) * 0.03
        var y := 0.015 + float(row) * 0.022

        box(
            Vector3(x, y, -0.118),
            Vector3(0.023, 0.017, 0.008),
            SILVER
        )

        box(
            Vector3(x, y, -0.123),
            Vector3(0.017, 0.011, 0.004),
            DARK
        )

        create_led(
            Vector3(x + 0.009, y + 0.009, -0.126),
            GREEN
        )


func create_ventilation() -> void:
    for index in range(20):
        box(
            Vector3(
                -0.19 + float(index) * 0.02,
                0.051,
                0.045
            ),
            Vector3(0.008, 0.003, 0.08),
            DARK
        )


func create_cables() -> void:
    var colors: Array[Color] = [
        Color("#3878c2"),
        Color("#e2bc45"),
        Color("#4b9b73"),
        Color("#787f87")
    ]

    for index in range(4):
        var x := -0.165 + float(index) * 0.03

        box(
            Vector3(x, 0.037, -0.14),
            Vector3(0.016, 0.012, 0.035),
            colors[index]
        )

        box(
            Vector3(x, 0.025, -0.18),
            Vector3(0.006, 0.006, 0.065),
            colors[index]
        )

        connect_port(
            index + 12,
            "device-%03d" % (index + 1)
        )


func connect_port(
    port: int,
    target_id: String
) -> bool:
    if port < 0 or port >= PORT_COUNT:
        return false

    if target_id.strip_edges().is_empty():
        return false

    if connected_ports.has(port):
        return false

    connected_ports[port] = target_id

    update_leds()

    return true


func disconnect_port(port: int) -> bool:
    if not connected_ports.has(port):
        return false

    connected_ports.erase(port)
    update_leds()

    return true


func update_leds() -> void:
    super.update_leds()

    for port in range(PORT_COUNT):
        var index := port + 1

        if index >= led_materials.size():
            continue

        if not connected_ports.has(port):
            led_materials[index].emission_enabled = false
            led_materials[index].albedo_color = DARK


func get_device_information() -> Dictionary:
    var information := super.get_device_information()

    information["port_count"] = PORT_COUNT
    information["connected_ports"] = connected_ports.duplicate()

    return information
