extends Node3D

var metal: StandardMaterial3D
var plastic: StandardMaterial3D

var materials: Dictionary = {}


func _ready() -> void:
    metal = preload(
        "res://assets/materials/environment/streetlight_metal.tres"
    ).duplicate()

    metal.albedo_color = Color("#b5b8bc")

    plastic = preload(
        "res://assets/materials/drone/plastic.tres"
    ).duplicate()

    plastic.albedo_color = Color("#747c84")
    plastic.normal_enabled = false

    create_atm()
    create_collision()


func create_atm() -> void:
    var dark := material(Color("#20262c"))
    var black := material(Color("#090d12"))
    var silver := material(Color("#a5adb5"))
    var blue := material(Color("#23465f"))

    # Main cabinet.
    part("Cabinet",
        Vector3(0, 0.9, 0),
        Vector3(0.78, 1.8, 0.48), metal)

    part("Base",
        Vector3(0, 0.06, 0),
        Vector3(0.84, 0.12, 0.54), dark)

    # Upper identification panel.
    part("Header",
        Vector3(0, 1.68, 0.255),
        Vector3(0.74, 0.20, 0.04), blue)

    label_text("CAIXA 24H",
        Vector3(0, 1.68, 0.28),
        32, Color("#e1e9ef"))

    # Front panel.
    part("FrontPanel",
        Vector3(0, 1.20, 0.25),
        Vector3(0.72, 0.73, 0.05), plastic)

    part("ScreenFrame",
        Vector3(-0.055, 1.39, 0.286),
        Vector3(0.48, 0.32, 0.035), black)

    var screen := material(Color("#12343c"))
    screen.emission_enabled = true
    screen.emission = Color("#164650")
    screen.emission_energy_multiplier = 0.7

    part("Screen",
        Vector3(-0.055, 1.39, 0.307),
        Vector3(0.43, 0.26, 0.008), screen)

    label_text("BEM-VINDO",
        Vector3(-0.055, 1.43, 0.314),
        22, Color("#a6f5db"))

    label_text("Insira seu cartão",
        Vector3(-0.055, 1.35, 0.314),
        15, Color("#a6f5db"))

    # Card reader.
    part("CardReader",
        Vector3(0.245, 1.30, 0.30),
        Vector3(0.10, 0.09, 0.06), dark)

    part("CardSlot",
        Vector3(0.245, 1.30, 0.334),
        Vector3(0.075, 0.012, 0.008), black)

    # Keypad support.
    part("KeypadBase",
        Vector3(-0.09, 1.04, 0.34),
        Vector3(0.36, 0.06, 0.22), dark)

    for row in range(4):
        for column in range(3):
            part("Key",
                Vector3(
                    -0.19 + column * 0.065,
                    1.078,
                    0.27 + row * 0.044
                ),
                Vector3(0.048, 0.015, 0.034),
                silver)

    var colors: Array[Color] = [
        Color("#b84b48"),
        Color("#c4a84a"),
        Color("#4b9564")
    ]

    for i in range(3):
        part("ActionKey",
            Vector3(0.035, 1.078, 0.28 + i * 0.052),
            Vector3(0.055, 0.015, 0.035),
            material(colors[i]))

    # Cash dispenser.
    part("CashDispenser",
        Vector3(0, 0.78, 0.265),
        Vector3(0.53, 0.15, 0.06), dark)

    part("CashSlot",
        Vector3(0, 0.78, 0.30),
        Vector3(0.43, 0.055, 0.015), black)

    # Receipt printer.
    part("ReceiptSlot",
        Vector3(0.23, 0.94, 0.28),
        Vector3(0.18, 0.025, 0.025), black)

    # Integrated camera.
    part("CameraHousing",
        Vector3(0.27, 1.55, 0.286),
        Vector3(0.065, 0.055, 0.035), black)

    part("CameraLens",
        Vector3(0.27, 1.55, 0.307),
        Vector3(0.026, 0.026, 0.009),
        material(Color("#34536a")))

    var led := material(Color("#39dba1"))
    led.emission_enabled = true
    led.emission = Color("#39dba1")

    part("StatusLED",
        Vector3(0.245, 1.37, 0.285),
        Vector3(0.025, 0.012, 0.012), led)

    # Lower maintenance panel.
    part("MaintenancePanel",
        Vector3(0, 0.38, 0.25),
        Vector3(0.66, 0.55, 0.025), plastic)

    part("MaintenanceLock",
        Vector3(0.25, 0.40, 0.27),
        Vector3(0.025, 0.035, 0.015), silver)


func material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var result := StandardMaterial3D.new()
    result.albedo_color = color
    result.roughness = 0.75

    materials[color] = result
    return result


func part(
    object_name: String,
    location: Vector3,
    dimensions: Vector3,
    surface: Material
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions

    visual.name = object_name
    visual.mesh = mesh
    visual.position = location
    visual.material_override = surface
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual, true)


func label_text(
    value: String,
    location: Vector3,
    font_size_value: int,
    color: Color
) -> void:
    var text := Label3D.new()

    text.text = value
    text.position = location
    text.font_size = font_size_value
    text.pixel_size = 0.001
    text.modulate = color
    text.outline_size = 0

    add_child(text)


func create_collision() -> void:
    var body := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    body.name = "ATMCollision"
    shape.size = Vector3(0.84, 1.8, 0.54)

    collider.shape = shape
    collider.position = Vector3(0, 0.9, 0)

    body.add_child(collider)
    add_child(body)
