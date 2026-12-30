extends RefCounted

const G = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

static var housing := G.material("#252b30")
static var panel := G.material("#10171c")
static var indicator := G.material("#45dc91", true)
static var marking := G.material("#c8d0d6", true)
static var screw := G.material("#a5adb5")


static func create(parent: Node3D, center: Vector3) -> void:
    var reader := Node3D.new()
    reader.name = "CardReader"
    parent.add_child(reader)
    reader.position = center

    G.box(
        reader, Vector3(0, 0.018, 0),
        Vector3(0.26, 0.036, 0.32),
        housing, false
    )

    G.box(
        reader, Vector3(0, 0.039, 0),
        Vector3(0.225, 0.008, 0.285),
        panel, false
    )

    # Green access arrow.
    G.box(
        reader, Vector3(0, 0.045, 0.085),
        Vector3(0.012, 0.002, 0.06),
        indicator, false
    )

    for side in [-1.0, 1.0]:
        var arrow := G.box(
            reader,
            Vector3(side * 0.018, 0.045, 0.108),
            Vector3(0.012, 0.002, 0.045),
            indicator, false
        )

        arrow.rotation.y = -side * PI / 4.0

    # Contactless card outline.
    for side in [-1.0, 1.0]:
        G.box(
            reader,
            Vector3(-0.025 + side * 0.029, 0.045, -0.025),
            Vector3(0.004, 0.002, 0.042),
            marking, false
        )

        G.box(
            reader,
            Vector3(-0.025, 0.045, -0.025 + side * 0.021),
            Vector3(0.058, 0.002, 0.004),
            marking, false
        )

    # Contactless signal arcs.
    for radius in [0.018, 0.028, 0.038]:
        create_signal_arc(reader, float(radius))

    # Reader status indicator.
    G.box(
        reader, Vector3(0, 0.045, -0.118),
        Vector3(0.085, 0.002, 0.005),
        indicator, false
    )

    # Mounting screws.
    for x in [-0.117, 0.117]:
        for z in [-0.145, 0.145]:
            var mesh := CylinderMesh.new()
            mesh.top_radius = 0.005
            mesh.bottom_radius = 0.005
            mesh.height = 0.002
            mesh.radial_segments = 8
            mesh.rings = 0
            mesh.material = screw

            var visual := MeshInstance3D.new()
            visual.mesh = mesh
            visual.cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            )

            reader.add_child(visual)
            visual.position = Vector3(x, 0.037, z)

    var label := Label3D.new()
    label.text = "APROXIME O CARTÃO"
    label.font_size = 32
    label.pixel_size = 0.00032
    label.outline_size = 0
    label.modulate = Color("#c8d0d6")
    label.shaded = false

    reader.add_child(label)
    label.position = Vector3(0, 0.046, -0.082)
    label.rotation.x = -PI / 2.0
    label.rotation.y = PI


static func create_signal_arc(
    parent: Node3D,
    radius: float
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(marking)

    for i in range(8):
        var a := -0.85 + float(i) * 1.7 / 8.0
        var b := -0.85 + float(i + 1) * 1.7 / 8.0

        var points := [
            signal_point(radius, a),
            signal_point(radius + 0.003, a),
            signal_point(radius + 0.003, b),
            signal_point(radius, b)
        ]

        for index in [0, 1, 2, 0, 2, 3]:
            surface.set_normal(Vector3.UP)
            surface.add_vertex(points[index])

    var visual := MeshInstance3D.new()
    visual.mesh = surface.commit()
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )
    parent.add_child(visual)


static func signal_point(radius: float, angle: float) -> Vector3:
    return Vector3(
        0.018 + cos(angle) * radius,
        0.045,
        -0.025 + sin(angle) * radius
    )
