extends RefCounted

const PLASTIC = preload(
    "res://assets/textures/drone/plastic/Plastic012A_1K-JPG_Color.jpg"
)

var residence: Node3D

var plastic_material: StandardMaterial3D
var dark_material: StandardMaterial3D
var steel_material: StandardMaterial3D
var green_material: StandardMaterial3D

var key_transforms: Array[Transform3D] = []
var vent_transforms: Array[Transform3D] = []
var indicator_parts: Array[MeshInstance3D] = []


func generate(owner: Node3D, computer: Vector3) -> void:
    residence = owner

    plastic_material = StandardMaterial3D.new()
    plastic_material.albedo_texture = PLASTIC
    plastic_material.albedo_color = Color("#858585")
    plastic_material.roughness = 0.85
    plastic_material.texture_filter = (
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    )

    dark_material = residence.get_material(Color("#202328"))
    steel_material = residence.get_material(Color("#858b90"))

    green_material = StandardMaterial3D.new()
    green_material.albedo_color = Color("#40bd76")
    green_material.emission_enabled = true
    green_material.emission = Color("#40bd76")
    green_material.emission_energy_multiplier = 1.2

    create_computer_case(
        computer + Vector3(1, 1.17, -0.1)
    )

    create_keyboard(
        computer + Vector3(0, 0.94, 0.2)
    )

    create_mouse(
        computer + Vector3(0.43, 0.91, 0.22)
    )

    create_router(
        computer + Vector3(0.65, 0.91, -0.29)
    )

    create_batch("KeyboardKeys", key_transforms, dark_material)
    create_batch("ComputerVents", vent_transforms, dark_material)

    if "--disable-residence-equipment-batching" not in OS.get_cmdline_user_args():
        batch_static_indicators()

    print("[ComputerDetails] Case, keyboard, mouse and router generated")


func part(
    object_name: String,
    position: Vector3,
    size: Vector3,
    material: Material
) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size

    var visual := MeshInstance3D.new()
    visual.name = object_name
    visual.mesh = mesh
    visual.position = position
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(visual, true)

    if material == green_material:
        if object_name in ["PowerIndicator", "RouterStatusLED"]:
            indicator_parts.append(visual)

    return visual


func create_computer_case(origin: Vector3) -> void:
    var body := residence.get_node_or_null(
        "ComputerCase"
    ) as MeshInstance3D

    if body != null:
        body.material_override = plastic_material

    part("CaseFront",
        origin + Vector3(0, 0, 0.23),
        Vector3(0.23, 0.48, 0.015),
        plastic_material)

    part("FrontVentPanel",
        origin + Vector3(0, -0.055, 0.24),
        Vector3(0.19, 0.30, 0.008),
        steel_material)

    for row in range(19):
        for column in range(7):
            var offset := Vector3(
                -0.075 + float(column) * 0.025,
                -0.19 + float(row) * 0.015,
                0.245
            )

            vent_transforms.append(Transform3D(
                Basis.from_scale(Vector3(0.017, 0.008, 0.003)),
                origin + offset
            ))

    for i in range(14):
        vent_transforms.append(Transform3D(
            Basis.from_scale(Vector3(0.003, 0.008, 0.24)),
            origin + Vector3(
                0.121,
                -0.12 + float(i) * 0.018,
                -0.025
            )
        ))

    part("PowerButton",
        origin + Vector3(0, 0.19, 0.243),
        Vector3(0.045, 0.045, 0.008),
        dark_material)

    part("PowerIndicator",
        origin + Vector3(0, 0.19, 0.249),
        Vector3(0.014, 0.014, 0.004),
        green_material)

    for i in range(2):
        var x := -0.045 + float(i) * 0.09

        part("USBPort",
            origin + Vector3(x, 0.12, 0.243),
            Vector3(0.033, 0.015, 0.006),
            dark_material)

        part("USBContact",
            origin + Vector3(x, 0.12, 0.247),
            Vector3(0.025, 0.005, 0.002),
            steel_material)

    for x in [-0.095, 0.095]:
        for y in [-0.22, 0.22]:
            part("CaseScrew",
                origin + Vector3(float(x), float(y), 0.24),
                Vector3(0.008, 0.008, 0.004),
                steel_material)


func create_keyboard(origin: Vector3) -> void:
    var rows: Array[String] = [
        "1234567890",
        "QWERTYUIOP",
        "ASDFGHJKL",
        "ZXCVBNM"
    ]

    for row in range(rows.size()):
        var characters := rows[row]

        for column in range(characters.length()):
            var location := origin + Vector3(
                -0.215 + float(column) * 0.032
                    + float(row) * 0.008,
                0.026,
                -0.065 + float(row) * 0.032
            )

            add_key(location, Vector3(0.028, 0.012, 0.027))
            add_key_label(characters.substr(column, 1), location)

    for i in range(3):
        add_key(
            origin + Vector3(
                0.14 + float(i) * 0.032, 0.026, -0.065
            ),
            Vector3(0.028, 0.012, 0.027)
        )

    add_key(
        origin + Vector3(-0.065, 0.026, 0.066),
        Vector3(0.19, 0.012, 0.027)
    )

    add_key(
        origin + Vector3(-0.205, 0.026, 0.066),
        Vector3(0.06, 0.012, 0.027)
    )

    for i in range(3):
        add_key(
            origin + Vector3(
                0.13 + float(i) * 0.032, 0.026, 0.066
            ),
            Vector3(0.028, 0.012, 0.027)
        )

    add_key(
        origin + Vector3(0.162, 0.026, 0.034),
        Vector3(0.028, 0.012, 0.027)
    )


func add_key(location: Vector3, size: Vector3) -> void:
    key_transforms.append(Transform3D(
        Basis.from_scale(size), location
    ))


func add_key_label(value: String, location: Vector3) -> void:
    var label := Label3D.new()
    label.text = value
    label.font_size = 24
    label.pixel_size = 0.00035
    label.outline_size = 0
    label.modulate = Color("#bfc4c7")
    label.rotation.x = -PI * 0.5
    label.position = location + Vector3(0, 0.0065, 0)

    residence.add_child(label)


func create_mouse(origin: Vector3) -> void:
    part("MousePad",
        origin + Vector3(0, 0.005, 0),
        Vector3(0.25, 0.01, 0.28),
        dark_material)

    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 16
    mesh.rings = 8

    var mouse := MeshInstance3D.new()
    mouse.name = "MouseBody"
    mouse.mesh = mesh
    mouse.scale = Vector3(0.075, 0.043, 0.12)
    mouse.position = origin + Vector3(0, 0.032, 0)
    mouse.material_override = plastic_material
    mouse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(mouse)

    part("MouseButtonLeft",
        origin + Vector3(-0.018, 0.045, -0.027),
        Vector3(0.032, 0.009, 0.044),
        plastic_material)

    part("MouseButtonRight",
        origin + Vector3(0.018, 0.045, -0.027),
        Vector3(0.032, 0.009, 0.044),
        plastic_material)

    part("MouseScroll",
        origin + Vector3(0, 0.054, -0.024),
        Vector3(0.009, 0.012, 0.021),
        steel_material)

    var cable: Array[Vector3] = [
        origin + Vector3(0, 0.025, -0.058),
        origin + Vector3(0.01, 0.018, -0.12),
        origin + Vector3(0.07, 0.014, -0.20),
        origin + Vector3(0.18, 0.008, -0.28),
        origin + Vector3(0.40, 0.008, -0.45),
        origin + Vector3(0.57, 0.015, -0.55)
    ]

    for i in range(cable.size() - 1):
        rod("MouseCable", cable[i], cable[i + 1],
            0.0025, dark_material)


func create_router(origin: Vector3) -> void:
    part("RouterBody",
        origin + Vector3(0, 0.025, 0),
        Vector3(0.23, 0.05, 0.15),
        plastic_material)

    part("RouterFront",
        origin + Vector3(0, 0.025, 0.077),
        Vector3(0.22, 0.04, 0.005),
        dark_material)

    for i in range(5):
        part("RouterStatusLED",
            origin + Vector3(
                -0.07 + float(i) * 0.035,
                0.025, 0.081
            ),
            Vector3(0.009, 0.005, 0.003),
            green_material if i < 4 else dark_material)

    for side in [-1.0, 1.0]:
        var x := float(side) * 0.09

        rod("RouterAntenna",
            origin + Vector3(x, 0.045, -0.06),
            origin + Vector3(x + float(side) * 0.025,
                0.24, -0.065),
            0.006, dark_material)

    for i in range(4):
        part("EthernetPort",
            origin + Vector3(
                -0.065 + float(i) * 0.037,
                0.025, -0.077
            ),
            Vector3(0.026, 0.018, 0.004),
            steel_material)

        part("EthernetSocket",
            origin + Vector3(
                -0.065 + float(i) * 0.037,
                0.025, -0.080
            ),
            Vector3(0.020, 0.012, 0.003),
            dark_material)


func rod(
    object_name: String,
    a: Vector3,
    b: Vector3,
    radius: float,
    material: Material
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = a.distance_to(b)
    mesh.radial_segments = 8
    mesh.rings = 0

    var visual := MeshInstance3D.new()
    visual.name = object_name
    visual.mesh = mesh
    visual.position = (a + b) * 0.5
    visual.basis = Basis(
        Quaternion(Vector3.UP, (b - a).normalized())
    )
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(visual, true)


func create_batch(
    object_name: String,
    transforms: Array[Transform3D],
    material: Material
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = transforms.size()

    for i in range(transforms.size()):
        multimesh.set_instance_transform(i, transforms[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = object_name
    visual.multimesh = multimesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(visual)


func batch_static_indicators() -> void:
    if indicator_parts.size() < 2:
        return

    var transforms: Array[Transform3D] = []

    for visual in indicator_parts:
        if not is_instance_valid(visual):
            return

        var mesh := visual.mesh as BoxMesh

        if mesh == null:
            return

        if visual.get_active_material(0) != green_material:
            return

        var pose := visual.transform * Transform3D(
            Basis.from_scale(mesh.size),
            Vector3.ZERO
        )

        transforms.append(pose)

    create_batch(
        "ComputerStatusLEDs",
        transforms,
        green_material
    )

    for visual in indicator_parts:
        visual.visible = false

    print(
        "[ResidenceEquipmentBatch] Computer LEDs saved: ",
        indicator_parts.size() - 1
    )

    indicator_parts.clear()
