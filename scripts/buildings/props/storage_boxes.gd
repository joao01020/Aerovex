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
    # Bottom shelf: two different boxes.
    create_box(origin + Vector3(0, 0.34, -0.55),
        Vector3(0.52, 0.38, 0.68), 0.03, 0.90)

    create_box(origin + Vector3(0, 0.34, 0.48),
        Vector3(0.46, 0.29, 0.48), -0.06, 0.78)

    # Middle shelf: one box.
    create_box(origin + Vector3(0, 0.94, -0.72),
        Vector3(0.48, 0.32, 0.48), 0.04, 0.95)

    # Upper shelf: one box.
    create_box(origin + Vector3(0, 1.54, 0.42),
        Vector3(0.40, 0.28, 0.40), 0.05, 0.76)

    # Top shelf intentionally empty.

    create_batch()
    create_detail_batches()

    print("[StorageBoxes] Generated: ", transforms.size())


var detail_batches: Dictionary = {}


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


    group.free()


func detail(
    parent: Node3D,
    location: Vector3,
    size: Vector3,
    color: Color
) -> void:
    if not detail_batches.has(color):
        detail_batches[color] = []

    var local_pose := Transform3D(
        Basis.IDENTITY.scaled_local(size),
        location
    )

    detail_batches[color].append(
        parent.transform * local_pose
    )


func create_detail_batches() -> void:
    var index := 0

    for color in detail_batches:
        var poses: Array = detail_batches[color]

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE

        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.mesh = mesh
        batch.instance_count = poses.size()

        for i in range(poses.size()):
            batch.set_instance_transform(i, poses[i])

        var visual := MultiMeshInstance3D.new()
        visual.name = "CardboardDetailBatch_%d" % index
        visual.multimesh = batch
        visual.material_override = residence.get_material(color)
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        residence.add_child(visual)

        index += 1

    print("[StorageBoxes] Detail batches: ", index)
    detail_batches.clear()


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
