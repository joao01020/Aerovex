extends Node3D

enum SignType {
    NO_PARKING,
    STOP,
    PEDESTRIAN_CROSSING,
    SHARP_CURVE_LEFT,
    SHARP_CURVE_RIGHT,
    NARROW_BRIDGE
}

const TEXTURES := [
    preload("res://assets/textures/environment/traffic_signs/no_parking.svg"),
    preload("res://assets/textures/environment/traffic_signs/stop.svg"),
    preload("res://assets/textures/environment/traffic_signs/pedestrian_crossing.svg"),
    preload("res://assets/textures/environment/traffic_signs/sharp_curve_left.svg"),
    preload("res://assets/textures/environment/traffic_signs/sharp_curve_right.svg"),
    preload("res://assets/textures/environment/traffic_signs/narrow_bridge.svg")
]

const METAL = preload(
    "res://assets/materials/environment/streetlight_metal.tres"
)

static var face_materials: Dictionary = {}

var sign_type: int = SignType.STOP


func _ready() -> void:
    create_pole()
    create_plate()
    create_collision()


func create_pole() -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.035
    mesh.bottom_radius = 0.035
    mesh.height = 2.6
    mesh.radial_segments = 8

    add_visual(mesh, Vector3(0, 1.3, 0), METAL)


func create_plate() -> void:
    var size := 0.65
    var segments := 32
    var offset := 0.0
    var radius := size * 0.5

    match sign_type:
        SignType.STOP:
            segments = 8
            offset = PI / 8.0
            radius /= cos(offset)

        SignType.PEDESTRIAN_CROSSING, SignType.SHARP_CURVE_LEFT, SignType.SHARP_CURVE_RIGHT, SignType.NARROW_BRIDGE:
            segments = 4

    var plate := SurfaceTool.new()
    plate.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(segments):
        var angle_a := TAU * float(i) / segments + offset
        var angle_b := TAU * float(i + 1) / segments + offset

        var a := Vector3(
            cos(angle_a) * radius,
            sin(angle_a) * radius,
            0.0
        )

        var b := Vector3(
            cos(angle_b) * radius,
            sin(angle_b) * radius,
            0.0
        )

        var front := Vector3(0, 0, 0.008)
        var back := Vector3(0, 0, -0.008)

        for vertex in [
            back, a + back, b + back,
            front, b + front, a + front,
            a + back, a + front, b + front,
            a + back, b + front, b + back
        ]:
            plate.add_vertex(vertex)

    plate.generate_normals()

    add_visual(
        plate.commit(),
        Vector3(0, 2.35, 0.055),
        METAL
    )

    if not face_materials.has(sign_type):
        var material := StandardMaterial3D.new()
        material.albedo_texture = TEXTURES[sign_type]
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
        material.alpha_scissor_threshold = 0.5
        material.roughness = 0.8

        face_materials[sign_type] = material

    var face := QuadMesh.new()
    face.size = Vector2(size, size)

    add_visual(
        face,
        Vector3(0, 2.35, 0.065),
        face_materials[sign_type]
    )

    for y in [2.18, 2.52]:
        var bracket := BoxMesh.new()
        bracket.size = Vector3(0.13, 0.045, 0.045)

        add_visual(
            bracket,
            Vector3(0, y, 0.025),
            METAL
        )


func create_collision() -> void:
    var body := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := CylinderShape3D.new()

    shape.radius = 0.035
    shape.height = 2.6

    collider.shape = shape
    collider.position.y = 1.3

    add_child(body)
    body.add_child(collider)


func add_visual(
    mesh: Mesh,
    location: Vector3,
    material: Material
) -> void:
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = location
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)
