extends Node3D

@export var venue_name: String = "PULSO"

var materials: Dictionary = {}
var batches: Dictionary = {}


func _ready() -> void:
    if "--disable-nightclub-decor" in OS.get_cmdline_user_args():
        return

    create_materials()
    create_sign()
    create_planters()
    create_accent_lighting()
    flush_batches()

    set_process(false)
    set_physics_process(false)

    print("[NightclubDecor] Static decoration initialized.")
    print("[NightclubDecor] Additional dynamic lights: 0")


func create_materials() -> void:
    materials["metal"] = create_material(
        Color("#151820")
    )

    materials["panel"] = create_material(
        Color("#080b14")
    )

    materials["purple"] = create_material(
        Color("#a855f7"), true
    )

    materials["cyan"] = create_material(
        Color("#22d3ee"), true
    )

    materials["plant"] = create_material(
        Color("#345b40")
    )


func create_material(
    color: Color,
    luminous: bool = false
) -> StandardMaterial3D:

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    if luminous:
        material.shading_mode = (
            BaseMaterial3D.SHADING_MODE_UNSHADED
        )

    return material


func add_box(
    material_key: String,
    center: Vector3,
    dimensions: Vector3
) -> void:

    if not batches.has(material_key):
        batches[material_key] = []

    batches[material_key].append(
        Transform3D(
            Basis.IDENTITY.scaled(dimensions),
            center
        )
    )


func create_sign() -> void:
    var sign_z: float = -3.75

    # Black metal supports.
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 2.1

        add_box(
            "metal",
            Vector3(x, 1.4, sign_z),
            Vector3(0.10, 2.8, 0.10)
        )

        create_collision(
            Vector3(x, 1.4, sign_z),
            Vector3(0.10, 2.8, 0.10)
        )

    # Sign backing.
    add_box(
        "panel",
        Vector3(0, 2.8, sign_z),
        Vector3(4.5, 0.78, 0.16)
    )

    # Luminous frame.
    add_box(
        "purple",
        Vector3(0, 3.15, sign_z + 0.09),
        Vector3(4.4, 0.035, 0.025)
    )

    add_box(
        "cyan",
        Vector3(0, 2.45, sign_z + 0.09),
        Vector3(4.4, 0.035, 0.025)
    )

    for side in [-1.0, 1.0]:
        add_box(
            "purple",
            Vector3(float(side) * 2.2, 2.8, sign_z + 0.09),
            Vector3(0.035, 0.70, 0.025)
        )

    var sign_label := Label3D.new()

    sign_label.name = "NightclubSign"
    sign_label.text = venue_name
    sign_label.font_size = 100
    sign_label.pixel_size = 0.006
    sign_label.outline_size = 0
    sign_label.modulate = Color("#f0e7ff")
    sign_label.position = Vector3(
        0, 2.8, sign_z + 0.11
    )

    sign_label.shaded = false

    add_child(sign_label)


func create_planters() -> void:
    var foliage_mesh := SphereMesh.new()

    foliage_mesh.radius = 0.5
    foliage_mesh.height = 1.0
    foliage_mesh.radial_segments = 8
    foliage_mesh.rings = 4
    foliage_mesh.material = materials["plant"] as Material

    var leaves: Array[Transform3D] = []

    for side in [-1.0, 1.0]:
        var x: float = float(side) * 4.48
        var z: float = 3.4

        add_box(
            "metal",
            Vector3(x, 0.35, z),
            Vector3(0.65, 0.65, 0.65)
        )

        add_box(
            "panel",
            Vector3(x, 0.68, z),
            Vector3(0.60, 0.06, 0.60)
        )

        add_box(
            "purple",
            Vector3(x, 0.16, z + 0.331),
            Vector3(0.58, 0.035, 0.02)
        )

        create_collision(
            Vector3(x, 0.35, z),
            Vector3(0.65, 0.65, 0.65)
        )

        for i in range(5):
            var angle: float = float(i) * TAU / 5.0

            leaves.append(
                Transform3D(
                    Basis.IDENTITY.scaled(
                        Vector3(0.27, 0.55, 0.27)
                    ),
                    Vector3(
                        x + cos(angle) * 0.15,
                        0.92,
                        z + sin(angle) * 0.15
                    )
                )
            )

        leaves.append(
            Transform3D(
                Basis.IDENTITY.scaled(
                    Vector3(0.30, 0.65, 0.30)
                ),
                Vector3(x, 1.08, z)
            )
        )

    create_batch(
        "NightclubFoliage",
        foliage_mesh,
        leaves
    )


func create_accent_lighting() -> void:
    # Decorative LED strips on the side edges.
    # No additional point lights or shadows.

    for side in [-1.0, 1.0]:
        var x: float = float(side) * 6.3

        for segment in range(3):
            var z: float = -2.5 + float(segment) * 2.5

            add_box(
                "metal",
                Vector3(x, 0.16, z),
                Vector3(0.10, 0.12, 1.8)
            )

            add_box(
                "cyan" if segment == 1 else "purple",
                Vector3(x, 0.23, z),
                Vector3(0.055, 0.02, 1.75)
            )


func create_collision(
    center: Vector3,
    dimensions: Vector3
) -> void:

    var body := StaticBody3D.new()
    body.position = center

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = dimensions
    collision.shape = shape

    body.add_child(collision)
    add_child(body)


func flush_batches() -> void:
    for key in batches.keys():
        var mesh := BoxMesh.new()

        mesh.size = Vector3.ONE
        mesh.material = materials[key] as Material

        create_batch(
            "Decor_" + str(key),
            mesh,
            batches[key]
        )

    batches.clear()


func create_batch(
    batch_name: String,
    mesh: Mesh,
    poses: Array
) -> void:

    if poses.is_empty():
        return

    var multimesh := MultiMesh.new()

    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = poses.size()

    for i in range(poses.size()):
        multimesh.set_instance_transform(i, poses[i])

    var visual := MultiMeshInstance3D.new()

    visual.name = batch_name
    visual.multimesh = multimesh

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)
