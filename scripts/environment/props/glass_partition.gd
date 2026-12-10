extends Node3D

@export var width: float = 4.0
@export var height: float = 3.0
@export var panel_count: int = 4
@export var has_door: bool = true
@export var frosted: bool = true

const FRAME := Color("#343c43")
const METAL := Color("#a4adb5")
const GLASS := Color(0.65, 0.82, 0.88, 0.13)
const FROSTED := Color(0.82, 0.88, 0.91, 0.55)

const FRAME_SIZE: float = 0.045
const GLASS_DEPTH: float = 0.012

var materials: Dictionary = {}


func _ready() -> void:
    width = maxf(width, 1.0)
    height = maxf(height, 2.2)
    panel_count = clampi(panel_count, 1, 16)

    create_partition()


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.35

    if color.a < 1.0:
        material.transparency = (
            BaseMaterial3D.TRANSPARENCY_ALPHA
        )

        material.cull_mode = (
            BaseMaterial3D.CULL_DISABLED
        )

    materials[color] = material

    return material


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    collision: bool = false
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    var mesh := BoxMesh.new()

    mesh.size = dimensions
    mesh.material = get_material(color)

    visual.mesh = mesh
    visual.position = location

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    if collision:
        var body := StaticBody3D.new()

        visual.add_child(body)

        var shape := BoxShape3D.new()
        shape.size = dimensions

        var collider := CollisionShape3D.new()
        collider.shape = shape

        body.add_child(collider)

    return visual


func create_partition() -> void:
    var panel_width := width / float(panel_count)

    # Horizontal structural frames.
    for y in [FRAME_SIZE / 2.0, height - FRAME_SIZE / 2.0]:
        box(
            Vector3(0, y, 0),
            Vector3(width, FRAME_SIZE, 0.07),
            FRAME,
            true
        )

    # Vertical structural frames.
    for index in range(panel_count + 1):
        var x := (
            -width / 2.0
            + float(index) * panel_width
        )

        box(
            Vector3(x, height / 2.0, 0),
            Vector3(FRAME_SIZE, height, 0.07),
            FRAME,
            true
        )

    var door_index := floori(float(panel_count) / 2.0)

    for index in range(panel_count):
        var x := (
            -width / 2.0
            + (float(index) + 0.5) * panel_width
        )

        if has_door and index == door_index:
            create_door(x, panel_width)
        else:
            create_glass_panel(x, panel_width)


func create_glass_panel(
    x: float,
    panel_width: float
) -> void:
    box(
        Vector3(x, height / 2.0, 0),
        Vector3(
            panel_width - FRAME_SIZE,
            height - FRAME_SIZE * 2.0,
            GLASS_DEPTH
        ),
        GLASS,
        true
    )

    if frosted:
        create_privacy_strip(x, panel_width)


func create_privacy_strip(
    x: float,
    panel_width: float
) -> void:
    box(
        Vector3(x, 1.15, 0),
        Vector3(
            panel_width - FRAME_SIZE,
            0.28,
            GLASS_DEPTH + 0.002
        ),
        FROSTED
    )

    for y in [0.96, 1.34]:
        box(
            Vector3(x, y, 0),
            Vector3(
                panel_width - FRAME_SIZE,
                0.025,
                GLASS_DEPTH + 0.002
            ),
            FROSTED
        )


func create_door(
    x: float,
    panel_width: float
) -> void:
    var door_height := minf(2.2, height - 0.15)
    var door_width := panel_width - 0.07

    box(
        Vector3(x, door_height / 2.0, 0),
        Vector3(
            door_width,
            door_height - 0.06,
            GLASS_DEPTH
        ),
        GLASS,
        true
    )

    for side in [-1.0, 1.0]:
        box(
            Vector3(
                x + side * door_width / 2.0,
                door_height / 2.0,
                0
            ),
            Vector3(0.025, door_height, 0.035),
            FRAME
        )

    for y in [0.04, door_height]:
        box(
            Vector3(x, y, 0),
            Vector3(door_width, 0.035, 0.04),
            FRAME
        )

    # Glass panel above the door.
    var upper_height := height - door_height

    if upper_height > 0.1:
        box(
            Vector3(
                x,
                door_height + upper_height / 2.0,
                0
            ),
            Vector3(
                panel_width - FRAME_SIZE,
                upper_height - FRAME_SIZE,
                GLASS_DEPTH
            ),
            GLASS,
            true
        )

    var handle_x := x + door_width * 0.34

    # Handles on both sides.
    for side in [-1.0, 1.0]:
        box(
            Vector3(handle_x, 1.05, side * 0.065),
            Vector3(0.025, 0.38, 0.025),
            METAL
        )

        for y in [0.89, 1.21]:
            box(
                Vector3(handle_x, y, side * 0.035),
                Vector3(0.025, 0.025, 0.065),
                METAL
            )

    # Door hinges.
    for y in [0.35, 1.85]:
        box(
            Vector3(
                x - door_width / 2.0,
                y,
                0
            ),
            Vector3(0.06, 0.09, 0.055),
            METAL
        )

    if frosted:
        create_privacy_strip(x, panel_width)
