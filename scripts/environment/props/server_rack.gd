extends Node3D

signal power_changed(value: bool)
signal fault_changed(value: bool)

@export var device_id: String = "server-001"
@export var powered: bool = true
@export var fault: bool = false

const WIDTH: float = 0.65
const HEIGHT: float = 2.1
const DEPTH: float = 0.95

const FRAME := Color("#414951")
const METAL := Color("#252b32")
const DARK := Color("#13191f")
const SILVER := Color("#849099")
const GREEN := Color("#55e6a5")
const BLUE := Color("#4e9fff")
const ORANGE := Color("#ffad42")

var materials: Dictionary = {}
var batches: Dictionary = {}

var led_materials: Array[StandardMaterial3D] = []
var led_colors: Array[Color] = []

var elapsed: float = 0.0
var animation_step: int = 0


func _ready() -> void:
    create_cabinet()
    create_server_units()
    create_network_switch()
    create_storage_units()
    create_ventilation()
    create_cables()
    create_collision()

    flush_batches()
    update_leds()


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.75
    material.metallic = 0.25

    materials[color] = material

    return material


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    if not batches.has(color):
        batches[color] = []

    var transform := Transform3D(
        Basis.IDENTITY.scaled(dimensions),
        location
    )

    batches[color].append(transform)


func flush_batches() -> void:
    for color in batches:
        var mesh := BoxMesh.new()

        mesh.size = Vector3.ONE
        mesh.material = get_material(color)

        var multimesh := MultiMesh.new()

        multimesh.transform_format = (
            MultiMesh.TRANSFORM_3D
        )

        multimesh.mesh = mesh

        var transforms: Array = batches[color]

        multimesh.instance_count = transforms.size()

        for index in range(transforms.size()):
            multimesh.set_instance_transform(
                index,
                transforms[index]
            )

        var visual := MultiMeshInstance3D.new()

        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

    batches.clear()


func create_cabinet() -> void:
    for x in [-0.30, 0.30]:
        for z in [-0.45, 0.45]:
            box(
                Vector3(x, 1.05, z),
                Vector3(0.045, HEIGHT, 0.045),
                FRAME
            )

        box(
            Vector3(x, 1.05, 0),
            Vector3(0.025, 2.0, 0.88),
            METAL
        )

    for y in [0.04, 2.06]:
        box(
            Vector3(0, y, 0),
            Vector3(WIDTH, 0.08, DEPTH),
            FRAME
        )

    box(
        Vector3(0, 1.05, 0.46),
        Vector3(0.60, 2.0, 0.025),
        METAL
    )

    for x in [-0.27, 0.27]:
        box(
            Vector3(x, 1.05, -0.44),
            Vector3(0.025, 1.96, 0.025),
            SILVER
        )

        for index in range(36):
            box(
                Vector3(
                    x,
                    0.18 + float(index) * 0.05,
                    -0.455
                ),
                Vector3(0.012, 0.012, 0.008),
                DARK
            )


func create_server_units() -> void:
    for index in range(8):
        var y := 0.85 + float(index) * 0.12

        box(
            Vector3(0, y, -0.04),
            Vector3(0.51, 0.105, 0.76),
            METAL
        )

        box(
            Vector3(0, y, -0.43),
            Vector3(0.50, 0.10, 0.025),
            DARK
        )

        for x in [-0.22, 0.22]:
            box(
                Vector3(x, y, -0.455),
                Vector3(0.025, 0.065, 0.025),
                SILVER
            )

        for vent in range(12):
            box(
                Vector3(
                    -0.16 + float(vent) * 0.021,
                    y,
                    -0.447
                ),
                Vector3(0.009, 0.055, 0.006),
                FRAME
            )

        create_led(
            Vector3(0.15, y + 0.02, -0.452),
            GREEN
        )

        create_led(
            Vector3(0.18, y + 0.02, -0.452),
            BLUE
        )


func create_network_switch() -> void:
    box(
        Vector3(0, 1.88, -0.15),
        Vector3(0.51, 0.09, 0.54),
        FRAME
    )

    for port in range(12):
        var x := -0.22 + float(port) * 0.04

        box(
            Vector3(x, 1.87, -0.43),
            Vector3(0.028, 0.026, 0.012),
            SILVER
        )

        box(
            Vector3(x, 1.87, -0.438),
            Vector3(0.020, 0.018, 0.008),
            DARK
        )

        if port < 8:
            create_led(
                Vector3(x, 1.905, -0.438),
                GREEN
            )


func create_storage_units() -> void:
    for row in range(3):
        var y := 0.30 + float(row) * 0.15

        box(
            Vector3(0, y, -0.04),
            Vector3(0.51, 0.13, 0.76),
            METAL
        )

        for column in range(4):
            var x := -0.18 + float(column) * 0.12

            box(
                Vector3(x, y, -0.43),
                Vector3(0.108, 0.10, 0.025),
                FRAME
            )

            box(
                Vector3(x, y, -0.45),
                Vector3(0.065, 0.025, 0.018),
                DARK
            )

            create_led(
                Vector3(
                    x + 0.035,
                    y + 0.035,
                    -0.451
                ),
                BLUE
            )


func create_ventilation() -> void:
    for index in range(18):
        box(
            Vector3(
                -0.23 + float(index) * 0.027,
                0.12,
                -0.43
            ),
            Vector3(0.012, 0.065, 0.015),
            SILVER
        )

    for x in [-0.15, 0.15]:
        box(
            Vector3(x, 2.105, 0),
            Vector3(0.22, 0.015, 0.22),
            DARK
        )

        for index in range(7):
            box(
                Vector3(
                    x - 0.09 + float(index) * 0.03,
                    2.115,
                    0
                ),
                Vector3(0.012, 0.012, 0.21),
                FRAME
            )


func create_cables() -> void:
    var colors: Array[Color] = [
        Color("#3878c2"),
        Color("#e2bc45"),
        Color("#4b9b73"),
        Color("#787f87")
    ]

    for index in range(4):
        var x := -0.22 + float(index) * 0.04
        var drop := 0.12 + float(index) * 0.045

        box(
            Vector3(x, 1.87, -0.47),
            Vector3(0.018, 0.018, 0.075),
            colors[index]
        )

        box(
            Vector3(x, 1.87 - drop / 2.0, -0.51),
            Vector3(0.014, drop, 0.014),
            colors[index]
        )

        box(
            Vector3(
                x - 0.055,
                1.87 - drop,
                -0.51
            ),
            Vector3(0.11, 0.014, 0.014),
            colors[index]
        )


func create_led(
    location: Vector3,
    color: Color
) -> void:
    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color

    var mesh := BoxMesh.new()

    mesh.size = Vector3(0.012, 0.009, 0.006)
    mesh.material = material

    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.position = location

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    led_materials.append(material)
    led_colors.append(color)


func create_collision() -> void:
    var body := StaticBody3D.new()

    body.name = "ServerCollision"

    add_child(body)

    body.position.y = HEIGHT / 2.0

    var shape := BoxShape3D.new()

    shape.size = Vector3(WIDTH, HEIGHT, DEPTH)

    var collider := CollisionShape3D.new()

    collider.shape = shape

    body.add_child(collider)


func _process(delta: float) -> void:
    elapsed += delta

    if elapsed < 0.25:
        return

    elapsed = fmod(elapsed, 0.25)

    animation_step = (animation_step + 1) % 60

    update_leds()


func update_leds() -> void:
    for index in range(led_materials.size()):
        var material := led_materials[index]

        if not powered:
            material.albedo_color = DARK
            material.emission_enabled = false
            continue

        var color := ORANGE if fault else led_colors[index]

        var active := (
            (animation_step + index * 3) % 5 != 0
        )

        if fault:
            active = animation_step % 4 < 2

        material.albedo_color = color if active else DARK
        material.emission_enabled = active
        material.emission = color
        material.emission_energy_multiplier = 1.8


func set_power(value: bool) -> void:
    if powered == value:
        return

    powered = value

    update_leds()
    power_changed.emit(value)


func set_fault(value: bool) -> void:
    if fault == value:
        return

    fault = value

    update_leds()
    fault_changed.emit(value)


func is_operational() -> bool:
    return powered and not fault


func get_device_information() -> Dictionary:
    return {
        "id": device_id,
        "type": "server",
        "powered": powered,
        "fault": fault,
        "operational": is_operational()
    }
