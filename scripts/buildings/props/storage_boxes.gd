extends RefCounted

const CARDBOARD = preload(
    "res://assets/textures/environment/cardboard/Cardboard004_1K-JPG_Color.jpg"
)

var residence: Node3D
var cardboard_material: StandardMaterial3D
var transforms: Array[Transform3D] = []
var colors: Array[Color] = []


func generate(owner: Node3D, origin: Vector3) -> void:
    residence = owner

    cardboard_material = StandardMaterial3D.new()
    cardboard_material.albedo_texture = CARDBOARD
    cardboard_material.roughness = 1.0
    cardboard_material.vertex_color_use_as_albedo = true
    cardboard_material.texture_filter = (
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    )

    # Lower shelf.
    create_box(origin + Vector3(0, 0.34, -0.55),
        Vector3(0.52, 0.38, 0.68), 0.03, 0.90)

    create_box(origin + Vector3(0, 0.34, 0.48),
        Vector3(0.46, 0.29, 0.48), -0.06, 0.78)

    # Middle shelf.
    create_box(origin + Vector3(0, 0.94, -0.72),
        Vector3(0.48, 0.32, 0.48), 0.04, 0.95)

    create_box(origin + Vector3(0, 0.94, -0.05),
        Vector3(0.42, 0.24, 0.55), -0.04, 0.84)

    create_box(origin + Vector3(0, 0.94, 0.65),
        Vector3(0.50, 0.35, 0.48), 0.02, 1.0)

    # Upper shelf.
    create_box(origin + Vector3(0, 1.54, -0.68),
        Vector3(0.36, 0.22, 0.42), -0.08, 0.88)

    create_box(origin + Vector3(0, 1.54, -0.12),
        Vector3(0.40, 0.28, 0.40), 0.05, 0.76)

    # Top shelf.
    create_box(origin + Vector3(0, 2.14, 0.48),
        Vector3(0.45, 0.30, 0.58), -0.03, 0.93)

    create_batch()

    print("[StorageBoxes] Generated: ", transforms.size())


func create_box(
    origin: Vector3,
    size: Vector3,
    angle: float,
    brightness: float
) -> void:
    var rotation := Basis(Vector3.UP, angle)

    transforms.append(Transform3D(
        rotation.scaled_local(size),
        origin + Vector3.UP * size.y * 0.5
    ))

    colors.append(Color(
        brightness, brightness, brightness, 1.0
    ))

    var group := Node3D.new()
    group.name = "CardboardDetails"
    group.position = origin
    group.rotation.y = angle
    residence.add_child(group, true)

    var tape := Color("#bda47b")

    # Packing tape across the top.
    detail(group,
        Vector3(0, size.y + 0.001, 0),
        Vector3(size.x, 0.003, 0.055),
        tape)

    # Tape folded over the front.
    detail(group,
        Vector3(size.x * 0.5 + 0.001, size.y - 0.045, 0),
        Vector3(0.003, 0.09, 0.055),
        tape)

    # Shipping label.
    detail(group,
        Vector3(size.x * 0.5 + 0.002, size.y * 0.52, -size.z * 0.23),
        Vector3(0.003, 0.065, 0.105),
        Color("#d5d2c7"))

    # Printed barcode.
    for i in range(9):
        detail(group,
            Vector3(
                size.x * 0.5 + 0.004,
                size.y * 0.52,
                -size.z * 0.23 - 0.035 + i * 0.008
            ),
            Vector3(0.002, 0.035, 0.003 if i % 3 == 0 else 0.005),
            Color("#353535"))


func detail(
    parent: Node3D,
    location: Vector3,
    size: Vector3,
    color: Color
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = location
    visual.material_override = residence.get_material(color)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)


func create_batch() -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = cardboard_material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_colors = true
    multimesh.mesh = mesh
    multimesh.instance_count = transforms.size()

    for i in range(transforms.size()):
        multimesh.set_instance_transform(i, transforms[i])
        multimesh.set_instance_color(i, colors[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = "CardboardBoxes"
    visual.multimesh = multimesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(visual)
