extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const ESP32Pickup = preload(
    "res://scripts/environment/equipment/esp32_pickup.gd"
)

const DARK := Color("#25292d")
const STEEL := Color("#92999d")
const GREEN := Color("#286344")
const GOLD := Color("#bba15e")
const BLACK := Color("#171b1e")
const BLUE := Color("#304c75")

var residence: Node3D


func generate(
    owner: Node3D,
    computer: Vector3,
    workbench: Vector3
) -> void:
    residence = owner

    create_secondary_monitor(
        computer + Vector3(-0.89, 0.91, -0.20)
    )

    create_soldering_station(
        workbench + Vector3(0.94, 0.91, -0.24)
    )

    create_esp32(
        workbench + Vector3(-0.25, 0.931, 0.12)
    )

    create_circuit_board(
        workbench + Vector3(0.30, 0.93, -0.12),
        0.24, 0.18, -0.18
    )

    create_circuit_board(
        workbench + Vector3(0.25, 0.93, 0.24),
        0.16, 0.12, 0.25
    )

    create_power_supply(workbench + Vector3(-0.95, 1.06, -0.3))

    print("[ElectronicsWorkbench] Equipment generated")


func part(
    parent: Node3D,
    location: Vector3,
    size: Vector3,
    color: Color
) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = location
    visual.material_override = residence.get_material(color)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
    return visual


func create_group(
    group_name: String,
    location: Vector3
) -> Node3D:
    var group := Node3D.new()
    group.name = group_name
    group.position = location
    residence.add_child(group)
    return group


func create_secondary_monitor(origin: Vector3) -> void:
    var group := create_group("SecondaryMonitor", origin)
    group.rotation.y = deg_to_rad(15.0)

    part(group, Vector3(0, 0.025, 0),
        Vector3(0.30, 0.05, 0.23), DARK)

    part(group, Vector3(0, 0.15, 0),
        Vector3(0.065, 0.24, 0.065), STEEL)

    part(group, Vector3(0, 0.41, 0),
        Vector3(0.80, 0.46, 0.075), DARK)

    var screen := part(
        group, Vector3(0, 0.41, 0.041),
        Vector3(0.73, 0.39, 0.008),
        Color("#10231f")
    )

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#10231f")
    material.emission_enabled = true
    material.emission = Color("#102b24")
    material.emission_energy_multiplier = 0.7
    screen.material_override = material

    var terminal := Label3D.new()
    terminal.text = "Function checkSignal(signal) {\n    If signal > 70 {\n        Return True\n    }\n    Return False\n}\n\nCreate signal = 85\nview(checkSignal(signal))"
    terminal.font_size = 32
    terminal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    terminal.pixel_size = 0.00085
    terminal.modulate = Color("#75d9a2")
    terminal.outline_size = 0
    terminal.position = Vector3(-0.31, 0.41, 0.047)
    group.add_child(terminal)


func create_soldering_station(origin: Vector3) -> void:
    var group := create_group("SolderingStation", origin)

    if (
        AerovexFeatures.enabled("drone-repair-station")
        and AerovexFeatures.enabled("drone-damaged-recovery")
    ):
        var repair_station := preload(
            "res://scripts/buildings/props/drone_repair_station.gd"
        ).new()

        repair_station.name = "DroneRepairStation"

        group.add_child(repair_station)


    part(group, Vector3(0, 0.075, 0),
        Vector3(0.32, 0.15, 0.28), BLUE)

    part(group, Vector3(0, 0.075, 0.145),
        Vector3(0.29, 0.12, 0.015), DARK)

    part(group, Vector3(-0.055, 0.095, 0.155),
        Vector3(0.13, 0.045, 0.008), BLACK)

    var display := Label3D.new()
    display.text = "320 C"
    display.font_size = 32
    display.pixel_size = 0.0009
    display.modulate = Color("#ff684d")
    display.outline_size = 0
    display.position = Vector3(-0.055, 0.095, 0.161)
    group.add_child(display)

    part(group, Vector3(0.095, 0.075, 0.17),
        Vector3(0.045, 0.045, 0.035), STEEL)

    part(group, Vector3(-0.36, 0.025, 0.20),
        Vector3(0.20, 0.05, 0.25), DARK)

    part(group, Vector3(-0.36, 0.055, 0.27),
        Vector3(0.15, 0.015, 0.10),
        Color("#b8a34d"))

    part(group, Vector3(-0.36, 0.10, 0.13),
        Vector3(0.12, 0.14, 0.08), STEEL)

    var iron := create_group(
        "SolderingIron",
        origin + Vector3(-0.36, 0.18, 0.13)
    )

    iron.rotation.x = deg_to_rad(-20.0)

    rod(iron, Vector3.ZERO,
        Vector3(0, 0, 0.13), 0.018, DARK)

    rod(iron, Vector3.ZERO,
        Vector3(0, 0, -0.085), 0.009, STEEL)

    rod(iron, Vector3(0, 0, -0.085),
        Vector3(0, 0, -0.12), 0.004, STEEL)

    var cable: Array[Vector3] = [
        Vector3(-0.10, 0.05, 0.15),
        Vector3(-0.15, 0.025, 0.30),
        Vector3(-0.28, 0.025, 0.36),
        Vector3(-0.36, 0.07, 0.31),
        Vector3(-0.36, 0.224, 0.252)
    ]

    for i in range(cable.size() - 1):
        rod(group, cable[i], cable[i + 1],
            0.005, BLACK)


func rod(
    parent: Node3D,
    a: Vector3,
    b: Vector3,
    radius: float,
    color: Color
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = a.distance_to(b)
    mesh.radial_segments = 8
    mesh.rings = 0

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = (a + b) * 0.5

    visual.basis = Basis(
        Quaternion(Vector3.UP, (b - a).normalized())
    )

    visual.material_override = residence.get_material(color)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)


func create_circuit_board(
    origin: Vector3,
    width: float,
    depth: float,
    angle: float
) -> void:
    var group := create_group("CircuitBoard", origin)
    group.rotation.y = angle

    part(group, Vector3(0, 0.009, 0),
        Vector3(width, 0.018, depth), GREEN)

    part(group, Vector3(0, 0.027, 0),
        Vector3(width * 0.25, 0.018, depth * 0.35),
        BLACK)

    for side in [-1.0, 1.0]:
        for i in range(6):
            var z := (float(i) - 2.5) * depth * 0.055

            part(group,
                Vector3(float(side) * width * 0.17, 0.020, z),
                Vector3(width * 0.08, 0.005, 0.006),
                GOLD)

    for i in range(5):
        var x := (float(i) - 2.0) * width * 0.14

        part(group,
            Vector3(x, 0.019, depth * 0.35),
            Vector3(0.012, 0.003, 0.018), GOLD)

        part(group,
            Vector3(x, 0.019, depth * 0.25),
            Vector3(0.002, 0.003, depth * 0.16),
            GOLD)

    for i in range(3):
        rod(group,
            Vector3(width * 0.35, 0.018,
                (float(i) - 1.0) * depth * 0.22),
            Vector3(width * 0.35, 0.045,
                (float(i) - 1.0) * depth * 0.22),
            0.009, DARK)

    part(group,
        Vector3(-width * 0.37, 0.035, -depth * 0.22),
        Vector3(0.035, 0.034, 0.04), STEEL)

    part(group,
        Vector3(-width * 0.37, 0.035, depth * 0.22),
        Vector3(0.035, 0.034, 0.04), BLACK)


func create_power_supply(origin: Vector3) -> void:
    var group := create_group("PowerSupplyDetails", origin)

    # Front panel.
    part(group, Vector3(0, 0, 0.204),
        Vector3(0.43, 0.28, 0.012), DARK)

    # Digital displays.
    for i in range(2):
        var x := -0.105 + float(i) * 0.21

        part(group, Vector3(x, 0.075, 0.214),
            Vector3(0.17, 0.065, 0.012), BLACK)

        var display := Label3D.new()
        display.text = "12.0 V" if i == 0 else "0.50 A"
        display.font_size = 32
        display.pixel_size = 0.0011
        display.modulate = Color("#ff493b")
        display.outline_size = 0
        display.position = Vector3(x, 0.075, 0.222)
        group.add_child(display)

    # Voltage and current adjustment knobs.
    for x in [-0.13, -0.035]:
        rod(group,
            Vector3(x, -0.035, 0.212),
            Vector3(x, -0.035, 0.247),
            0.028, STEEL)

    # Positive and negative terminals.
    for i in range(2):
        var x := 0.075 + float(i) * 0.075
        var color := Color("#b83232") if i == 0 else BLACK

        rod(group,
            Vector3(x, -0.065, 0.212),
            Vector3(x, -0.065, 0.245),
            0.018, color)

        rod(group,
            Vector3(x, -0.065, 0.245),
            Vector3(x, -0.065, 0.247),
            0.008, BLACK)

    # Power switch.
    part(group, Vector3(-0.16, -0.105, 0.216),
        Vector3(0.045, 0.035, 0.015), BLACK)

    part(group, Vector3(-0.16, -0.105, 0.225),
        Vector3(0.018, 0.008, 0.003),
        Color("#b83232"))

    # Side ventilation slots.
    for side in [-1.0, 1.0]:
        for i in range(8):
            part(group,
                Vector3(
                    float(side) * 0.226,
                    0.055,
                    -0.14 + float(i) * 0.025
                ),
                Vector3(0.003, 0.10, 0.012),
                BLACK)


    if "--disable-residence-equipment-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(group)

        print(
            "[ResidenceEquipmentBatch] Power supply saved: ",
            removed
        )


func create_esp32(origin: Vector3) -> void:
    var board := ESP32Pickup.new()

    board.name = "ESP32Pickup"
    board.position = origin
    board.rotation.y = 0.12

    residence.add_child(board)

    board.call_deferred("resolve_inventory")

    print("[ElectronicsWorkbench] ESP32 generated.")
