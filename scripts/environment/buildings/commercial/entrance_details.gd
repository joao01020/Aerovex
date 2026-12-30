extends RefCounted

const METAL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)

const GRANITE = preload(
    "res://assets/materials/environment/subway_floor.tres"
)

const PAINTED_METAL = preload(
    "res://assets/materials/environment/subway_sign.tres"
)

static var glass := create_material("#233b49", 0.22, 0.25)
static var rubber := create_material("#202428", 0.0, 0.85)
static var reader := create_material("#151b20", 0.0, 0.45)
static var indicator := create_material("#54d99a", 0.0, 0.5, true)


static func create(
    parent: Node3D,
    origin: Vector3,
    width: float,
    front: float
) -> void:
    var entrance := Node3D.new()
    entrance.name = "CommercialEntrance"
    parent.add_child(entrance)
    entrance.position = origin

    var z := front - 0.18

    # Double glass doors.
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 0.39

        box(
            entrance, Vector3(x, 1.5, z),
            Vector3(0.75, 2.48, 0.065), glass
        )

        # Vertical door frames.
        for edge in [-1.0, 1.0]:
            box(
                entrance,
                Vector3(x + edge * 0.365, 1.5, z - 0.025),
                Vector3(0.045, 2.48, 0.09), METAL
            )

        # Horizontal door frames.
        for y in [0.26, 2.74]:
            box(
                entrance, Vector3(x, y, z - 0.025),
                Vector3(0.77, 0.055, 0.09), METAL
            )

        # Stainless steel pull handles.
        var handle_x: float = float(side) * 0.15

        var mesh := CylinderMesh.new()
        mesh.top_radius = 0.018
        mesh.bottom_radius = 0.018
        mesh.height = 0.65
        mesh.radial_segments = 12
        mesh.rings = 0
        mesh.material = METAL

        var handle := MeshInstance3D.new()
        handle.mesh = mesh
        handle.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        entrance.add_child(handle)
        handle.position = Vector3(handle_x, 1.4, z - 0.13)

        for y in [1.14, 1.66]:
            box(
                entrance,
                Vector3(handle_x, y, z - 0.075),
                Vector3(0.035, 0.035, 0.11), METAL
            )

    # Central rubber seal.
    box(
        entrance, Vector3(0, 1.5, z - 0.025),
        Vector3(0.018, 2.48, 0.08), rubber
    )

    # Outer entrance frame.
    for side in [-1.0, 1.0]:
        box(
            entrance,
            Vector3(side * 0.82, 1.5, z - 0.025),
            Vector3(0.08, 2.6, 0.13), METAL
        )

    box(
        entrance, Vector3(0, 2.8, z - 0.025),
        Vector3(1.72, 0.08, 0.13), METAL
    )

    # Granite threshold.
    box(
        entrance, Vector3(0, 0.23, z - 0.14),
        Vector3(1.8, 0.06, 0.42), GRANITE
    )

    # Electronic access reader.
    box(
        entrance, Vector3(1.02, 1.35, z),
        Vector3(0.12, 0.20, 0.055), reader
    )

    box(
        entrance, Vector3(1.02, 1.41, z - 0.03),
        Vector3(0.065, 0.012, 0.005), indicator
    )

    # Weathered canopy front trim.
    box(
        entrance,
        Vector3(0, 3.2, front - 1.17),
        Vector3(width * 0.85, 0.22, 0.04),
        PAINTED_METAL
    )

    if "--disable-commercial-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )
        batcher.merge_children(entrance)

        if "--disable-entrance-metal-batching" not in OS.get_cmdline_user_args():
            var removed: int = batcher.merge_children(
                entrance, true
            )

            if removed > 0:
                print(
                    "[EntranceMetalBatch] Commercial | Removed: ",
                    removed
                )


static func create_material(
    color: String,
    metallic: float,
    roughness: float,
    unshaded: bool = false
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(color)
    material.metallic = metallic
    material.roughness = roughness

    if unshaded:
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    return material


static func box(
    parent: Node3D,
    center: Vector3,
    size: Vector3,
    material: Material
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)
    visual.position = center
