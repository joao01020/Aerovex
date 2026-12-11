extends Node3D

enum ScreenMode {
    OFF,
    TERMINAL,
    CODE,
    NETWORK
}

@export var screen_mode: ScreenMode = ScreenMode.TERMINAL

const WOOD := Color("#a18b70")
const METAL := Color("#50565d")
const PLASTIC := Color("#20252b")
const FABRIC := Color("#343c43")
const PAPER := Color("#deddd5")
const SCREEN := Color("#101c24")
const GREEN := Color("#71c9ae")
const BLUE := Color("#639dcc")
const ORANGE := Color("#d9a66c")

var batches: Dictionary = {}
var materials: Dictionary = {}


func _ready() -> void:
    create_desk()
    create_chair()
    create_monitor()
    create_keyboard()
    create_mouse()
    create_computer()
    create_accessories()
    create_cables()

    flush_batches()


func get_material(
    color: Color,
    emissive: bool = false
) -> StandardMaterial3D:
    var key := "%s:%s" % [color, emissive]

    if materials.has(key):
        return materials[key]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    if emissive:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.5

    materials[key] = material

    return material


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    collision: bool = false,
    emissive: bool = false,
    yaw: float = 0.0
) -> void:
    var material := get_material(color, emissive)

    var key := "%s:%s" % [color, emissive]

    if not batches.has(key):
        batches[key] = {
            "material": material,
            "transforms": []
        }

    var basis := Basis(
        Vector3.UP,
        deg_to_rad(yaw)
    ).scaled_local(dimensions)

    var transform := Transform3D(
        basis,
        location
    )

    batches[key]["transforms"].append(transform)

    if collision:
        var body := StaticBody3D.new()
        add_child(body)

        body.position = location
        body.rotation.y = deg_to_rad(yaw)

        var shape := BoxShape3D.new()
        shape.size = dimensions

        var collider := CollisionShape3D.new()
        collider.shape = shape

        body.add_child(collider)


func flush_batches() -> void:
    for key in batches:
        var batch: Dictionary = batches[key]

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = batch["material"]

        var multimesh := MultiMesh.new()

        multimesh.transform_format = (
            MultiMesh.TRANSFORM_3D
        )

        multimesh.mesh = mesh

        var transforms: Array = batch["transforms"]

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


func create_desk() -> void:
    box(
        Vector3(0, 0.76, 0),
        Vector3(1.8, 0.06, 0.85),
        WOOD,
        true
    )

    for x in [-0.79, 0.79]:
        for z in [-0.33, 0.33]:
            box(
                Vector3(x, 0.36, z),
                Vector3(0.055, 0.72, 0.055),
                METAL,
                true
            )

        box(
            Vector3(x, 0.65, 0),
            Vector3(0.055, 0.055, 0.72),
            METAL
        )

    box(
        Vector3(0, 0.65, 0.33),
        Vector3(1.6, 0.08, 0.05),
        METAL
    )


func create_chair() -> void:
    var center := Vector3(0, 0, -0.85)

    box(
        center + Vector3(0, 0.47, 0),
        Vector3(0.48, 0.09, 0.46),
        FABRIC,
        true
    )

    box(
        center + Vector3(0, 0.78, -0.23),
        Vector3(0.46, 0.52, 0.08),
        FABRIC,
        true
    )

    box(
        center + Vector3(0, 0.24, 0),
        Vector3(0.08, 0.40, 0.08),
        METAL
    )

    for side in [-1.0, 1.0]:
        box(
            center + Vector3(side * 0.26, 0.61, 0),
            Vector3(0.06, 0.22, 0.06),
            PLASTIC
        )

        box(
            center + Vector3(side * 0.26, 0.72, 0),
            Vector3(0.08, 0.045, 0.30),
            FABRIC
        )

    for index in range(5):
        var angle := float(index) * TAU / 5.0

        var direction := Vector3(
            sin(angle), 0, cos(angle)
        )

        box(
            center + direction * 0.16
                + Vector3(0, 0.09, 0),
            Vector3(0.045, 0.045, 0.32),
            METAL,
            false,
            false,
            rad_to_deg(angle)
        )

        box(
            center + direction * 0.31
                + Vector3(0, 0.045, 0),
            Vector3(0.07, 0.09, 0.06),
            PLASTIC
        )


func create_monitor() -> void:
    box(
        Vector3(0, 0.815, 0.24),
        Vector3(0.28, 0.05, 0.20),
        PLASTIC
    )

    box(
        Vector3(0, 0.96, 0.24),
        Vector3(0.055, 0.28, 0.055),
        METAL
    )

    box(
        Vector3(0, 1.20, 0.24),
        Vector3(0.62, 0.38, 0.055),
        PLASTIC,
        true
    )

    box(
        Vector3(0, 1.20, 0.209),
        Vector3(0.58, 0.34, 0.008),
        SCREEN,
        false,
        screen_mode != ScreenMode.OFF
    )

    if screen_mode != ScreenMode.OFF:
        create_screen_content()

        box(
            Vector3(0.27, 1.02, 0.207),
            Vector3(0.009, 0.009, 0.005),
            GREEN,
            false,
            true
        )


func create_screen_content() -> void:
    var primary := GREEN

    match screen_mode:
        ScreenMode.CODE:
            primary = BLUE

        ScreenMode.NETWORK:
            primary = ORANGE

    box(
        Vector3(0, 1.35, 0.202),
        Vector3(0.56, 0.025, 0.003),
        METAL
    )

    if screen_mode == ScreenMode.NETWORK:
        for index in range(12):
            var height := (
                0.035
                + float((index * 7) % 11) * 0.015
            )

            box(
                Vector3(
                    -0.23 + float(index) * 0.041,
                    1.07 + height / 2.0,
                    0.202
                ),
                Vector3(0.025, height, 0.003),
                primary,
                false,
                true
            )

        return

    for row in range(10):
        var length := (
            0.12
            + float((row * 7) % 13) * 0.025
        )

        var start := -0.26

        if screen_mode == ScreenMode.CODE:
            start += float(row % 3) * 0.025

        box(
            Vector3(
                start + length / 2.0,
                1.31 - float(row) * 0.024,
                0.202
            ),
            Vector3(length, 0.006, 0.003),
            primary,
            false,
            true
        )


func create_keyboard() -> void:
    box(
        Vector3(0, 0.81, -0.16),
        Vector3(0.46, 0.035, 0.16),
        PLASTIC
    )

    for row in range(5):
        for column in range(15):
            box(
                Vector3(
                    -0.21 + float(column) * 0.029,
                    0.833,
                    -0.22 + float(row) * 0.027
                ),
                Vector3(0.024, 0.012, 0.022),
                FABRIC
            )


func create_mouse() -> void:
    box(
        Vector3(0.43, 0.795, -0.16),
        Vector3(0.24, 0.008, 0.24),
        FABRIC
    )

    box(
        Vector3(0.43, 0.82, -0.16),
        Vector3(0.065, 0.04, 0.11),
        PLASTIC
    )

    box(
        Vector3(0.43, 0.843, -0.13),
        Vector3(0.012, 0.008, 0.022),
        METAL
    )


func create_computer() -> void:
    box(
        Vector3(0.60, 0.25, 0.12),
        Vector3(0.23, 0.46, 0.43),
        PLASTIC,
        true
    )

    box(
        Vector3(0.60, 0.42, -0.10),
        Vector3(0.17, 0.06, 0.012),
        METAL
    )

    for index in range(6):
        box(
            Vector3(
                0.60,
                0.12 + float(index) * 0.025,
                -0.10
            ),
            Vector3(0.15, 0.009, 0.012),
            METAL
        )

    if screen_mode != ScreenMode.OFF:
        box(
            Vector3(0.55, 0.44, -0.11),
            Vector3(0.018, 0.018, 0.008),
            GREEN,
            false,
            true
        )


func create_accessories() -> void:
    for index in range(3):
        box(
            Vector3(
                -0.60,
                0.795 + float(index) * 0.003,
                -0.10
            ),
            Vector3(0.21, 0.003, 0.29),
            PAPER,
            false,
            false,
            float(index) * 7.0
        )

    box(
        Vector3(-0.64, 0.85, 0.25),
        Vector3(0.085, 0.11, 0.085),
        Color("#c6b9a5")
    )

    box(
        Vector3(-0.64, 0.907, 0.25),
        Vector3(0.065, 0.004, 0.065),
        Color("#49362b")
    )


func create_cables() -> void:
    box(
        Vector3(0, 0.94, 0.30),
        Vector3(0.014, 0.30, 0.014),
        PLASTIC
    )

    box(
        Vector3(0.30, 0.70, 0.35),
        Vector3(0.60, 0.014, 0.014),
        PLASTIC
    )

    box(
        Vector3(0.60, 0.58, 0.35),
        Vector3(0.014, 0.25, 0.014),
        PLASTIC
    )
