extends Node3D

enum DecorationType {
    PLANT,
    WASTE_BIN,
    WALL_CLOCK,
    WALL_ART,
    FIRE_EXTINGUISHER,
    WATER_DISPENSER
}

@export var decoration_type: DecorationType = DecorationType.PLANT
@export var decoration_seed: int = 2026

const DARK := Color("#30383e")
const METAL := Color("#929da5")
const WHITE := Color("#e1e5e8")
const BLACK := Color("#161c22")
const RED := Color("#b82e32")
const BLUE := Color("#639dcc")

var materials: Dictionary = {}
var rng := RandomNumberGenerator.new()

var hour_hand: Node3D
var minute_hand: Node3D
var second_hand: Node3D


func _ready() -> void:
    rng.seed = decoration_seed

    match decoration_type:
        DecorationType.PLANT:
            create_plant()

        DecorationType.WASTE_BIN:
            create_waste_bin()

        DecorationType.WALL_CLOCK:
            create_wall_clock()

        DecorationType.WALL_ART:
            create_wall_art()

        DecorationType.FIRE_EXTINGUISHER:
            create_fire_extinguisher()

        DecorationType.WATER_DISPENSER:
            create_water_dispenser()


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    if color.a < 1.0:
        material.transparency = (
            BaseMaterial3D.TRANSPARENCY_ALPHA
        )

    materials[color] = material

    return material


func create_visual(
    mesh: Mesh,
    location: Vector3,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.material_override = get_material(color)

    visual.position = location
    visual.rotation_degrees = rotation_value

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    return visual


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    return create_visual(
        mesh,
        location,
        color,
        rotation_value
    )


func cylinder(
    location: Vector3,
    top_radius: float,
    bottom_radius: float,
    cylinder_height: float,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var mesh := CylinderMesh.new()

    mesh.top_radius = top_radius
    mesh.bottom_radius = bottom_radius
    mesh.height = cylinder_height

    mesh.radial_segments = 12
    mesh.rings = 1

    return create_visual(
        mesh,
        location,
        color,
        rotation_value
    )


func sphere(
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var mesh := SphereMesh.new()

    mesh.radius = 0.5
    mesh.height = 1.0

    mesh.radial_segments = 8
    mesh.rings = 4

    var visual := create_visual(
        mesh,
        location,
        color,
        rotation_value
    )

    visual.scale = dimensions

    return visual


func create_collision(
    location: Vector3,
    dimensions: Vector3
) -> void:
    var body := StaticBody3D.new()

    body.name = "DecorationCollision"

    add_child(body)
    body.position = location

    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)


func create_plant() -> void:
    var pot_color := Color("#777e82")
    var soil_color := Color("#49392b")
    var stem_color := Color("#526a38")

    cylinder(
        Vector3(0, 0.20, 0),
        0.23,
        0.16,
        0.40,
        pot_color
    )

    cylinder(
        Vector3(0, 0.395, 0),
        0.245,
        0.245,
        0.045,
        pot_color.lightened(0.12)
    )

    cylinder(
        Vector3(0, 0.422, 0),
        0.21,
        0.21,
        0.012,
        soil_color
    )

    for index in range(5):
        var angle := float(index) * TAU / 5.0

        var direction := Vector3(
            sin(angle), 0, cos(angle)
        )

        var stem_height := rng.randf_range(
            0.55,
            0.85
        )

        cylinder(
            direction * 0.035
                + Vector3(
                    0,
                    0.42 + stem_height / 2.0,
                    0
                ),
            0.012,
            0.018,
            stem_height,
            stem_color
        )

        for leaf_index in range(4):
            var leaf_angle := (
                angle + float(leaf_index) * 1.7
            )

            var leaf_direction := Vector3(
                sin(leaf_angle),
                0,
                cos(leaf_angle)
            )

            var leaf_height := (
                0.60 + float(leaf_index) * 0.16
            )

            var leaf_color := Color("#487344").lightened(
                rng.randf_range(0.0, 0.22)
            )

            sphere(
                leaf_direction * 0.18
                    + Vector3(0, leaf_height, 0),
                Vector3(0.13, 0.045, 0.37),
                leaf_color,
                Vector3(
                    -25,
                    rad_to_deg(leaf_angle),
                    0
                )
            )

    create_collision(
        Vector3(0, 0.20, 0),
        Vector3(0.48, 0.40, 0.48)
    )


func create_waste_bin() -> void:
    cylinder(
        Vector3(0, 0.20, 0),
        0.15,
        0.12,
        0.40,
        DARK
    )

    cylinder(
        Vector3(0, 0.405, 0),
        0.16,
        0.16,
        0.025,
        METAL
    )

    cylinder(
        Vector3(0, 0.420, 0),
        0.13,
        0.13,
        0.008,
        BLACK
    )

    for index in range(16):
        var angle := float(index) * TAU / 16.0

        box(
            Vector3(
                sin(angle) * 0.138,
                0.21,
                cos(angle) * 0.138
            ),
            Vector3(0.008, 0.30, 0.008),
            METAL.darkened(0.25)
        )

    for index in range(5):
        sphere(
            Vector3(
                rng.randf_range(-0.08, 0.08),
                0.425,
                rng.randf_range(-0.08, 0.08)
            ),
            Vector3(0.055, 0.045, 0.06),
            WHITE
        )

    create_collision(
        Vector3(0, 0.21, 0),
        Vector3(0.32, 0.42, 0.32)
    )


func create_wall_clock() -> void:
    cylinder(
        Vector3.ZERO,
        0.18,
        0.18,
        0.045,
        DARK,
        Vector3(90, 0, 0)
    )

    cylinder(
        Vector3(0, 0, -0.027),
        0.163,
        0.163,
        0.012,
        WHITE,
        Vector3(90, 0, 0)
    )

    for index in range(12):
        var angle := float(index) * TAU / 12.0

        var marker_height := (
            0.022 if index % 3 == 0 else 0.012
        )

        box(
            Vector3(
                sin(angle) * 0.142,
                cos(angle) * 0.142,
                -0.036
            ),
            Vector3(0.008, marker_height, 0.004),
            BLACK,
            Vector3(0, 0, -rad_to_deg(angle))
        )

    hour_hand = create_clock_hand(
        0.085,
        0.009,
        BLACK,
        -0.041
    )

    minute_hand = create_clock_hand(
        0.125,
        0.006,
        BLACK,
        -0.047
    )

    second_hand = create_clock_hand(
        0.135,
        0.003,
        RED,
        -0.052
    )

    cylinder(
        Vector3(0, 0, -0.058),
        0.012,
        0.012,
        0.008,
        DARK,
        Vector3(90, 0, 0)
    )

    set_clock_time(23, 0, 0)


func create_clock_hand(
    hand_length: float,
    hand_width: float,
    color: Color,
    depth: float
) -> Node3D:
    var pivot := Node3D.new()

    add_child(pivot)
    pivot.position.z = depth

    var hand := box(
        Vector3.ZERO,
        Vector3(hand_width, hand_length, 0.004),
        color
    )

    hand.reparent(pivot, false)
    hand.position.y = hand_length / 2.0

    return pivot


func set_clock_time(
    hour: int,
    minute: int,
    second: int
) -> void:
    if not is_instance_valid(hour_hand):
        return

    var hours := (
        float(posmod(hour, 12))
        + float(posmod(minute, 60)) / 60.0
    )

    hour_hand.rotation_degrees.z = hours * 30.0

    minute_hand.rotation_degrees.z = (
        float(posmod(minute, 60)) * 6.0
    )

    second_hand.rotation_degrees.z = (
        float(posmod(second, 60)) * 6.0
    )


func create_wall_art() -> void:
    box(
        Vector3.ZERO,
        Vector3(0.80, 0.60, 0.035),
        DARK
    )

    box(
        Vector3(0, 0, -0.023),
        Vector3(0.74, 0.54, 0.012),
        WHITE
    )

    var colors: Array[Color] = [
        Color("#354f69"),
        Color("#639dcc"),
        Color("#a6b9c8"),
        Color("#a18b70")
    ]

    for index in range(8):
        var x := -0.29 + float(index) * 0.08
        var art_height := rng.randf_range(0.10, 0.42)

        box(
            Vector3(x, 0, -0.031),
            Vector3(0.055, art_height, 0.003),
            colors[index % colors.size()]
        )


func create_fire_extinguisher() -> void:
    cylinder(
        Vector3(0, 0.24, 0),
        0.075,
        0.075,
        0.42,
        RED
    )

    sphere(
        Vector3(0, 0.45, 0),
        Vector3(0.15, 0.10, 0.15),
        RED
    )

    cylinder(
        Vector3(0, 0.51, 0),
        0.025,
        0.025,
        0.08,
        METAL
    )

    box(
        Vector3(0, 0.565, 0.025),
        Vector3(0.035, 0.018, 0.12),
        BLACK
    )

    box(
        Vector3(0, 0.595, 0.015),
        Vector3(0.035, 0.012, 0.10),
        RED
    )

    cylinder(
        Vector3(0.095, 0.36, 0),
        0.012,
        0.012,
        0.29,
        BLACK
    )

    box(
        Vector3(0.055, 0.50, 0),
        Vector3(0.10, 0.022, 0.022),
        BLACK
    )

    box(
        Vector3(0, 0.27, -0.077),
        Vector3(0.09, 0.14, 0.008),
        WHITE
    )

    for index in range(5):
        box(
            Vector3(
                0,
                0.23 + float(index) * 0.018,
                -0.083
            ),
            Vector3(0.065, 0.005, 0.003),
            DARK
        )

    create_collision(
        Vector3(0, 0.30, 0),
        Vector3(0.20, 0.60, 0.18)
    )


func create_water_dispenser() -> void:
    box(
        Vector3(0, 0.43, 0),
        Vector3(0.32, 0.86, 0.34),
        WHITE
    )

    box(
        Vector3(0, 0.68, -0.174),
        Vector3(0.27, 0.28, 0.015),
        DARK
    )

    box(
        Vector3(0, 0.53, -0.20),
        Vector3(0.26, 0.025, 0.08),
        METAL
    )

    for index in range(8):
        box(
            Vector3(
                -0.10 + float(index) * 0.028,
                0.545,
                -0.20
            ),
            Vector3(0.012, 0.005, 0.06),
            BLACK
        )

    for side in [-1.0, 1.0]:
        var tap_color := RED if side < 0 else BLUE

        box(
            Vector3(side * 0.065, 0.76, -0.19),
            Vector3(0.045, 0.035, 0.05),
            tap_color
        )

        cylinder(
            Vector3(side * 0.065, 0.72, -0.21),
            0.009,
            0.009,
            0.045,
            METAL
        )

    cylinder(
        Vector3(0, 0.88, 0),
        0.07,
        0.07,
        0.06,
        WHITE
    )

    var water_color := Color(0.30, 0.58, 0.85, 0.65)

    cylinder(
        Vector3(0, 1.10, 0),
        0.135,
        0.135,
        0.38,
        water_color
    )

    sphere(
        Vector3(0, 1.29, 0),
        Vector3(0.27, 0.10, 0.27),
        water_color
    )

    for y in [0.98, 1.10, 1.22]:
        cylinder(
            Vector3(0, y, 0),
            0.139,
            0.139,
            0.012,
            water_color
        )

    create_collision(
        Vector3(0, 0.67, 0),
        Vector3(0.32, 1.34, 0.34)
    )


func get_decoration_type() -> String:
    match decoration_type:
        DecorationType.PLANT:
            return "plant"

        DecorationType.WASTE_BIN:
            return "waste_bin"

        DecorationType.WALL_CLOCK:
            return "wall_clock"

        DecorationType.WALL_ART:
            return "wall_art"

        DecorationType.FIRE_EXTINGUISHER:
            return "fire_extinguisher"

        DecorationType.WATER_DISPENSER:
            return "water_dispenser"

    return "unknown"
