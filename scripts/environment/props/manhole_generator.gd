extends RefCounted

const ResidentialLayout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

const METAL_TEXTURE = preload(
    "res://assets/textures/environment/power_meter_metal/Metal049A_Weathered.jpg"
)

const GRID_POSITIONS := [
    Vector3(-52.5, 0.005, -32.0),
    Vector3(-19.5, 0.005, -43.0),
    Vector3(-55.5, 0.005, 7.0),
    Vector3(-16.5, 0.005, 39.0),
    Vector3(-32.0, 0.005, -16.5),
    Vector3(-69.0, 0.005, 19.5),
    Vector3(16.5, 0.005, -34.0),
    Vector3(19.5, 0.005, 41.0)
]

const RESIDENTIAL_SAMPLES := [
    Vector2(0, 0.28),
    Vector2(0, 0.76),
    Vector2(1, 0.39),
    Vector2(1, 0.83),
    Vector2(2, 0.32),
    Vector2(2, 0.69),
    Vector2(3, 0.48)
]

var rng := RandomNumberGenerator.new()


func generate(parent: Node3D) -> void:
    rng.seed = 78291

    var root := Node3D.new()
    root.name = "Manholes"
    parent.add_child(root)

    var positions: Array[Vector3] = []

    for position in GRID_POSITIONS:
        positions.append(position)

    for sample in RESIDENTIAL_SAMPLES:
        var curve := ResidentialLayout.create_curve(int(sample.x))
        var distance: float = curve.get_baked_length() * float(sample.y)
        var position := curve.sample_baked(distance)

        var next := curve.sample_baked(
            minf(distance + 0.5, curve.get_baked_length())
        )

        var direction := (next - position).normalized()
        var lateral := Vector3(-direction.z, 0.0, direction.x)

        position += lateral * rng.randf_range(-1.8, 1.8)
        position.y = 0.012
        positions.append(position)

    var metal := StandardMaterial3D.new()
    metal.albedo_texture = METAL_TEXTURE
    metal.albedo_color = Color("#55514b")
    metal.metallic = 0.45
    metal.roughness = 0.88
    metal.vertex_color_use_as_albedo = true

    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color("#242321")
    dark.roughness = 0.95

    var rim := CylinderMesh.new()
    rim.top_radius = 0.36
    rim.bottom_radius = 0.36
    rim.height = 0.014
    rim.radial_segments = 32
    rim.rings = 0
    rim.material = metal

    var seam := CylinderMesh.new()
    seam.top_radius = 0.335
    seam.bottom_radius = 0.335
    seam.height = 0.016
    seam.radial_segments = 32
    seam.rings = 0
    seam.material = dark

    var cover := CylinderMesh.new()
    cover.top_radius = 0.325
    cover.bottom_radius = 0.325
    cover.height = 0.018
    cover.radial_segments = 32
    cover.rings = 0
    cover.material = metal

    var relief := BoxMesh.new()
    relief.size = Vector3(0.043, 0.004, 0.022)
    relief.material = metal

    var slot := BoxMesh.new()
    slot.size = Vector3(0.065, 0.002, 0.022)
    slot.material = dark

    var rim_transforms: Array[Transform3D] = []
    var seam_transforms: Array[Transform3D] = []
    var cover_transforms: Array[Transform3D] = []
    var relief_transforms: Array[Transform3D] = []
    var slot_transforms: Array[Transform3D] = []

    for position in positions:
        var angle := rng.randf_range(0.0, TAU)
        var basis := Basis(Vector3.UP, angle)

        rim_transforms.append(
            Transform3D(basis, position + Vector3.UP * 0.007)
        )

        seam_transforms.append(
            Transform3D(basis, position + Vector3.UP * 0.008)
        )

        cover_transforms.append(
            Transform3D(basis, position + Vector3.UP * 0.010)
        )

        for x in range(-4, 5):
            for z in range(-4, 5):
                var offset := Vector3(x * 0.065, 0.0, z * 0.065)

                if offset.length() > 0.275:
                    continue

                if absf(offset.x) < 0.04 and absf(offset.z) > 0.18:
                    continue

                relief_transforms.append(
                    Transform3D(
                        basis * Basis(Vector3.UP, PI / 4.0),
                        position + basis * offset + Vector3.UP * 0.020
                    )
                )

        for side in [-1.0, 1.0]:
            slot_transforms.append(
                Transform3D(
                    basis,
                    position
                    + basis * Vector3(0.0, 0.020, side * 0.235)
                )
            )

    create_batch(root, "Rims", rim, rim_transforms, true)
    create_batch(root, "Seams", seam, seam_transforms, false)
    create_batch(root, "Covers", cover, cover_transforms, true)
    create_batch(root, "Reliefs", relief, relief_transforms, true)
    create_batch(root, "LiftSlots", slot, slot_transforms, false)

    print("[Manholes] Generated: ", positions.size())


func create_batch(
    parent: Node3D,
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    vary_color: bool
) -> void:
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = vary_color
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for i in range(transforms.size()):
        batch.set_instance_transform(i, transforms[i])

        if vary_color:
            var shade := rng.randf_range(0.78, 1.0)
            batch.set_instance_color(
                i, Color(shade, shade, shade)
            )

    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
