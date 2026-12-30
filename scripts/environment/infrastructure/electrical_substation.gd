extends RefCounted

const Layout = preload(
    "res://scripts/environment/infrastructure/substation_layout.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const METAL = preload(
    "res://assets/materials/environment/streetlight_metal.tres"
)

var root: Node3D

var batches: Dictionary = {}

var gravel := StandardMaterial3D.new()
var plaster := StandardMaterial3D.new()
var equipment := StandardMaterial3D.new()
var ceramic := StandardMaterial3D.new()
var dark := StandardMaterial3D.new()


func generate(city: Node3D) -> void:
    var terrain := city.get_parent().get_node_or_null("Terrain")

    if terrain == null:
        push_error("[Substation] Terrain unavailable")
        return

    root = Node3D.new()
    root.name = "ElectricalSubstation"
    city.add_child(root)

    root.position = Layout.CENTER
    root.position.y = float(terrain.get("substation_height"))
    root.rotation.y = Layout.ROTATION

    gravel.albedo_color = Color.WHITE
    gravel.albedo_texture = preload("res://assets/textures/environment/substation_gravel/Gravel041_1K-JPG_Color.jpg")
    gravel.normal_enabled = true
    gravel.normal_texture = preload("res://assets/textures/environment/substation_gravel/Gravel041_1K-JPG_NormalGL.jpg")
    gravel.normal_scale = 0.65
    gravel.roughness = 0.95
    gravel.metallic = 0.0
    gravel.uv1_triplanar = true
    gravel.uv1_world_triplanar = true
    gravel.uv1_scale = Vector3(0.5, 0.5, 0.5)
    gravel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    plaster.albedo_color = Color.WHITE
    plaster.albedo_texture = preload("res://assets/textures/environment/substation_plaster/PaintedPlaster017_1K-JPG_Color.jpg")
    plaster.normal_enabled = true
    plaster.normal_texture = preload("res://assets/textures/environment/substation_plaster/PaintedPlaster017_1K-JPG_NormalGL.jpg")
    plaster.normal_scale = 0.45
    plaster.roughness = 0.95
    plaster.metallic = 0.0
    plaster.uv1_triplanar = true
    plaster.uv1_world_triplanar = true
    plaster.uv1_scale = Vector3(0.5, 0.5, 0.5)
    plaster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    equipment.albedo_color = Color("#65736d")
    equipment.metallic = 0.35
    equipment.roughness = 0.8

    ceramic.albedo_color = Color("#59453a")
    ceramic.roughness = 0.45

    dark.albedo_color = Color("#343b40")
    dark.roughness = 0.85

    create_box(
        Vector3(0, 0.10, 0),
        Vector3(Layout.WIDTH, 0.20, Layout.LENGTH),
        gravel,
        true
    )

    create_control_building()

    create_transformer(Vector3(-8, 0.2, 2))
    create_transformer(Vector3(8, 0.2, 2))

    create_gantry(Vector3(-8, 0.2, 10))
    create_gantry(Vector3(8, 0.2, 10))

    create_perimeter()
    create_batches()

    print("[Substation] Exterior generated")


func create_control_building() -> void:
    var center := Vector3(-10, 0.2, -9)

    var steel := METAL.duplicate() as StandardMaterial3D
    steel.albedo_color = Color("#a0aaa5")
    steel.metallic = 0.45

    var frame := StandardMaterial3D.new()
    frame.albedo_color = Color("#535c60")
    frame.metallic = 0.4
    frame.roughness = 0.65

    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color("#263b48")
    glass.metallic = 0.35
    glass.roughness = 0.22

    var roof_material := METAL.duplicate() as StandardMaterial3D
    roof_material.albedo_color = Color("#899397")

    create_box(
        center + Vector3.UP * 1.6,
        Vector3(8, 3.2, 6),
        plaster,
        true
    )

    create_control_roof(center, roof_material, frame)
    create_control_door(center, steel, frame)

    for x in [-2.5, 2.5]:
        create_control_window(
            center + Vector3(float(x), 1.95, 3.0),
            glass,
            frame
        )


func create_control_roof(
    center: Vector3,
    material: Material,
    frame: Material
) -> void:
    var pitch := deg_to_rad(12.0)
    var slope := tan(pitch)
    var roof_depth := 6.8
    var roof_height := 3.25 + 3.0 * slope

    var basis := Basis(Vector3.RIGHT, pitch)

    # Solid wall extension beneath the sloped roof.
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var vertices: Array[Vector3] = [
        Vector3(-4, 3.2, -3),
        Vector3(4, 3.2, -3),
        Vector3(-4, 3.2, 3),
        Vector3(4, 3.2, 3),
        Vector3(-4, roof_height + 3.0 * slope, -3),
        Vector3(4, roof_height + 3.0 * slope, -3),
        Vector3(-4, 3.25, 3),
        Vector3(4, 3.25, 3)
    ]

    var indices := [
        0, 5, 4, 0, 1, 5,
        2, 7, 3, 2, 6, 7,
        0, 6, 2, 0, 4, 6,
        1, 7, 5, 1, 3, 7,
        4, 7, 6, 4, 5, 7,
        0, 2, 3, 0, 3, 1
    ]

    for vertex_index in indices:
        var vertex: Vector3 = vertices[vertex_index]
        surface.add_vertex(vertex)

    surface.generate_normals()

    var extension := MeshInstance3D.new()
    extension.name = "ControlRoofWallExtension"
    extension.mesh = surface.commit()
    extension.material_override = plaster
    extension.position = center
    extension.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(extension)
    extension.create_convex_collision()

    create_box(
        center + Vector3.UP * (roof_height + 0.10),
        Vector3(8.8, 0.16, roof_depth / cos(pitch)),
        material,
        true,
        basis
    )

    # Raised seams along the metal roof.
    for i in range(29):
        var x := -4.2 + float(i) * 0.30

        create_box(
            center + Vector3(x, roof_height + 0.21, 0),
            Vector3(0.065, 0.065, roof_depth / cos(pitch)),
            material,
            false,
            basis
        )

    # Front gutter.
    var gutter_y := roof_height - 3.4 * slope + 0.05

    create_box(
        center + Vector3(0, gutter_y, 3.45),
        Vector3(8.8, 0.18, 0.22),
        frame
    )

    # Vertical drainage pipe.
    create_box(
        center + Vector3(4.05, gutter_y * 0.5, 3.15),
        Vector3(0.12, gutter_y, 0.12),
        frame
    )

    for height in [0.5, 1.5, 2.5]:
        create_box(
            center + Vector3(4.05, float(height), 3.15),
            Vector3(0.18, 0.055, 0.18),
            material
        )


func create_control_door(
    center: Vector3,
    steel: Material,
    frame: Material
) -> void:
    var origin := center + Vector3(0, 0, 3.06)

    for side in [-1.0, 1.0]:
        var x := float(side)

        create_box(
            origin + Vector3(x * 0.44, 1.2, 0),
            Vector3(0.86, 2.4, 0.09),
            steel
        )

        create_box(
            origin + Vector3(x * 0.93, 1.24, 0.04),
            Vector3(0.09, 2.48, 0.14),
            frame
        )

        # Lower ventilation panel.
        create_box(
            origin + Vector3(x * 0.44, 0.48, 0.06),
            Vector3(0.58, 0.52, 0.025),
            dark
        )

        for i in range(8):
            create_box(
                origin + Vector3(
                    x * 0.44,
                    0.26 + float(i) * 0.06,
                    0.09
                ),
                Vector3(0.56, 0.035, 0.065),
                frame,
                false,
                Basis(Vector3.RIGHT, deg_to_rad(25.0))
            )

        # Door handles.
        create_box(
            origin + Vector3(x * 0.15, 1.25, 0.13),
            Vector3(0.045, 0.26, 0.055),
            frame
        )

        for height in [1.14, 1.36]:
            create_box(
                origin + Vector3(
                    x * 0.15, float(height), 0.09
                ),
                Vector3(0.045, 0.045, 0.10),
                frame
            )

        # Visible hinges.
        for height in [0.35, 1.2, 2.1]:
            create_box(
                origin + Vector3(
                    x * 0.87, float(height), 0.09
                ),
                Vector3(0.09, 0.14, 0.09),
                frame
            )

    create_box(
        origin + Vector3(0, 2.46, 0.04),
        Vector3(1.95, 0.09, 0.14),
        frame
    )

    # Decorative electronic access reader.
    create_box(
        origin + Vector3(1.25, 1.35, 0),
        Vector3(0.16, 0.26, 0.09),
        dark
    )

    var indicator := StandardMaterial3D.new()
    indicator.albedo_color = Color("#d63b32")
    indicator.emission_enabled = true
    indicator.emission = Color("#d63b32")
    indicator.emission_energy_multiplier = 0.6

    create_box(
        origin + Vector3(1.25, 1.43, 0.055),
        Vector3(0.07, 0.025, 0.015),
        indicator
    )


func create_control_window(
    origin: Vector3,
    glass: Material,
    frame: Material
) -> void:
    create_box(
        origin + Vector3(0, 0, 0.045),
        Vector3(1.8, 0.95, 0.09),
        frame
    )

    # Three individual glass panels.
    for i in range(3):
        var x := -0.56 + float(i) * 0.56

        create_box(
            origin + Vector3(x, 0, 0.10),
            Vector3(0.51, 0.80, 0.025),
            glass
        )

    # Horizontal frame.
    for height in [-0.45, 0.0, 0.45]:
        create_box(
            origin + Vector3(0, float(height), 0.13),
            Vector3(1.8, 0.045, 0.055),
            frame
        )

    # External protective bars.
    for i in range(7):
        var x := -0.78 + float(i) * 0.26

        create_box(
            origin + Vector3(x, 0, 0.20),
            Vector3(0.035, 0.88, 0.035),
            frame
        )

    # Concrete windowsill.
    create_box(
        origin + Vector3(0, -0.52, 0.12),
        Vector3(1.95, 0.10, 0.28),
        CONCRETE
    )


func create_transformer(origin: Vector3) -> void:
    create_box(
        origin + Vector3.UP * 0.2,
        Vector3(6.5, 0.4, 5),
        CONCRETE,
        true
    )

    create_box(
        origin + Vector3.UP * 1.65,
        Vector3(4.2, 2.5, 2.8),
        equipment,
        true
    )

    create_box(
        origin + Vector3.UP * 3.0,
        Vector3(4.5, 0.2, 3.1),
        METAL
    )

    for side in [-1.0, 1.0]:
        for i in range(12):
            var x := -1.85 + float(i) * 0.33

            create_box(
                origin + Vector3(
                    x, 1.65, float(side) * 1.65
                ),
                Vector3(0.12, 2.1, 0.55),
                equipment
            )

    for i in range(3):
        var position := origin + Vector3(
            -1.3 + float(i) * 1.3,
            3.1,
            0
        )

        create_insulator(position, 1.1)


func create_insulator(
    origin: Vector3,
    height: float
) -> void:
    create_box(
        origin + Vector3.UP * height * 0.5,
        Vector3(0.16, height, 0.16),
        ceramic
    )

    for i in range(7):
        create_box(
            origin + Vector3.UP * (
                float(i) * height / 7.0 + 0.08
            ),
            Vector3(0.34, 0.07, 0.34),
            ceramic
        )

    create_box(
        origin + Vector3.UP * height,
        Vector3(0.18, 0.15, 0.18),
        METAL
    )


func create_gantry(origin: Vector3) -> void:
    for side in [-1.0, 1.0]:
        create_box(
            origin + Vector3(float(side) * 3.5, 3.5, 0),
            Vector3(0.3, 7.0, 0.3),
            METAL,
            true
        )

    create_box(
        origin + Vector3.UP * 7.0,
        Vector3(7.5, 0.35, 0.35),
        METAL
    )

    for i in range(3):
        create_insulator(
            origin + Vector3(
                -2.0 + float(i) * 2.0,
                7.18,
                0
            ),
            0.65
        )


func create_perimeter() -> void:
    var w := Layout.WIDTH * 0.5 - 0.5
    var d := Layout.LENGTH * 0.5 - 0.5

    create_fence(
        Vector3(-w, 0.2, -d),
        Vector3(-w, 0.2, d)
    )

    create_fence(
        Vector3(w, 0.2, -d),
        Vector3(w, 0.2, d)
    )

    create_fence(
        Vector3(-w, 0.2, d),
        Vector3(w, 0.2, d)
    )

    create_fence(
        Vector3(-w, 0.2, -d),
        Vector3(2, 0.2, -d)
    )

    create_fence(
        Vector3(8, 0.2, -d),
        Vector3(w, 0.2, -d)
    )

    create_fence(
        Vector3(2, 0.2, -d),
        Vector3(8, 0.2, -d)
    )


func create_fence(a: Vector3, b: Vector3) -> void:
    var length := a.distance_to(b)
    var direction := (b - a).normalized()
    var basis := Basis.looking_at(direction, Vector3.UP)

    var count := ceili(length / 2.5)

    for i in range(count + 1):
        var point := a.lerp(b, float(i) / float(count))

        create_box(
            point + Vector3.UP * 1.25,
            Vector3(0.12, 2.5, 0.12),
            METAL
        )

    for height in [0.2, 2.4]:
        create_box(
            (a + b) * 0.5 + Vector3.UP * float(height),
            Vector3(0.06, 0.06, length),
            METAL,
            false,
            basis
        )

    var bars := ceili(length / 0.25)

    for i in range(bars + 1):
        var point := a.lerp(b, float(i) / float(bars))

        create_box(
            point + Vector3.UP * 1.3,
            Vector3(0.035, 2.2, 0.035),
            METAL
        )

    create_collision(
        (a + b) * 0.5 + Vector3.UP * 1.25,
        Vector3(0.10, 2.5, length),
        basis
    )


func create_box(
    position: Vector3,
    size: Vector3,
    material: Material,
    collision: bool = false,
    basis: Basis = Basis.IDENTITY
) -> void:
    if not batches.has(material):
        batches[material] = []

    batches[material].append(
        Transform3D(
            basis.scaled_local(size),
            position
        )
    )

    if collision:
        create_collision(position, size, basis)


func create_collision(
    position: Vector3,
    size: Vector3,
    basis: Basis
) -> void:
    var body := StaticBody3D.new()
    root.add_child(body)
    body.transform = Transform3D(basis, position)

    var shape := BoxShape3D.new()
    shape.size = size

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


func create_batches() -> void:
    for material in batches:
        var transforms: Array = batches[material]

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = material

        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.mesh = mesh
        batch.instance_count = transforms.size()

        for i in range(transforms.size()):
            batch.set_instance_transform(i, transforms[i])

        var visual := MultiMeshInstance3D.new()
        visual.multimesh = batch
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        root.add_child(visual)
