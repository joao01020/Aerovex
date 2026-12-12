extends RefCounted

const STORAGE_POSITION := Vector3(72, 0, -72)

var root: Node3D

var steel: StandardMaterial3D
var dark_metal: StandardMaterial3D
var concrete: StandardMaterial3D
var yellow: StandardMaterial3D
var blue: StandardMaterial3D


func generate(city: Node3D, origin: Vector3) -> void:
    root = Node3D.new()
    root.name = "IndustrialStorage"
    city.add_child(root)
    root.position = origin

    create_materials()

    create_box(
        Vector3(0, 0.4, 0),
        Vector3(22, 0.4, 19),
        concrete,
        true
    )

    create_silo(Vector3(-5, 0.6, 2), 3.0, 14.0, "5")
    create_silo(Vector3(3, 0.6, 2), 2.5, 17.0, "4")

    create_silo(Vector3(8, 0.6, 6), 1.5, 5.0, "3")

    create_pipeline()
    create_pump(Vector3(-5, 0.6, -4.5))
    create_pump(Vector3(3, 0.6, -4.5))

    create_batches()

    print(
        "[IndustrialStorage] Initialized at: ",
        origin,
        " | Silos: 3 | Pumps: 2"
    )


func create_materials() -> void:
    steel = StandardMaterial3D.new()
    steel.albedo_texture = preload(
        "res://assets/textures/environment/power_meter_metal/Metal049A_Color.jpg"
    )
    steel.albedo_color = Color("#d1d5d6")
    steel.metallic = 0.65
    steel.roughness = 0.38
    steel.uv1_scale = Vector3(3, 5, 1)
    steel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    concrete = preload(
        "res://assets/materials/environment/building_concrete.tres"
    ).duplicate()

    dark_metal = create_material(Color("#555e64"), 0.45, 0.75)
    yellow = create_material(Color("#d5a329"), 0.2, 0.8)
    blue = create_material(Color("#275b83"), 0.25, 0.7)


func create_material(
    color: Color,
    metallic: float,
    roughness: float
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material


func create_silo(
    base: Vector3,
    radius: float,
    height: float,
    identification: String
) -> void:
    create_cylinder(
        base + Vector3.UP * 0.25,
        radius + 0.35,
        0.5,
        concrete,
        true
    )

    var tank_base := base + Vector3.UP * 0.5

    create_cylinder(
        tank_base + Vector3.UP * height * 0.5,
        radius,
        height,
        steel,
        true
    )

    # Horizontal metal seams.
    var ring_count := floori(height / 2.0)

    for i in range(1, ring_count + 1):
        create_cylinder(
            tank_base + Vector3.UP * float(i) * 1.8,
            radius + 0.025,
            0.045,
            dark_metal
        )

    # Shallow domed roof.
    var dome := SphereMesh.new()
    dome.radius = radius
    dome.height = 0.9
    dome.radial_segments = 20
    dome.rings = 6

    add_mesh(
        dome,
        tank_base + Vector3.UP * height,
        steel
    )

    create_cylinder(
        tank_base + Vector3.UP * (height + 0.5),
        0.45,
        0.25,
        dark_metal
    )

    create_railing(
        tank_base + Vector3.UP * (height + 0.15),
        radius * 0.85
    )

    if height > 10.0:
        create_ladder(tank_base, radius, height)

    # Tank identification.
    var label := Label3D.new()
    label.text = identification
    label.font_size = 96
    label.pixel_size = 0.012
    label.modulate = Color("#e3b23c")
    label.outline_size = 4
    label.outline_modulate = Color("#333333")
    label.shaded = true

    root.add_child(label)

    label.position = tank_base + Vector3(
        0, height * 0.55, -radius - 0.035
    )

    label.rotation.y = PI

    # Outlet pipe.
    var outlet := tank_base + Vector3(
        0, 0.9, -radius
    )

    create_pipe(
        outlet,
        outlet + Vector3(0, 0, -1.1),
        0.13,
        steel
    )

    create_pipe(
        outlet + Vector3(0, 0, -1.1),
        outlet + Vector3(0, -0.65, -1.1),
        0.13,
        steel
    )


func create_railing(
    base: Vector3,
    radius: float
) -> void:
    var count := 8

    for i in range(count):
        var angle := TAU * float(i) / count
        var next_angle := TAU * float(i + 1) / count

        var a := base + Vector3(
            cos(angle) * radius,
            0,
            sin(angle) * radius
        )

        var b := base + Vector3(
            cos(next_angle) * radius,
            0,
            sin(next_angle) * radius
        )

        create_pipe(a, a + Vector3.UP, 0.035, yellow)

        for level in [0.5, 1.0]:
            create_pipe(
                a + Vector3.UP * level,
                b + Vector3.UP * level,
                0.025,
                yellow
            )


func create_ladder(
    base: Vector3,
    radius: float,
    height: float
) -> void:
    var ladder_base := base + Vector3(
        radius + 0.20, 0, 0
    )

    for offset in [-0.25, 0.25]:
        var rail := ladder_base + Vector3(0, 0, offset)

        create_pipe(
            rail,
            rail + Vector3.UP * (height + 0.9),
            0.035,
            dark_metal
        )

    var rung_count := floori(height / 0.35)

    for i in range(rung_count):
        var y := 0.3 + float(i) * 0.35

        create_pipe(
            ladder_base + Vector3(0, y, -0.25),
            ladder_base + Vector3(0, y, 0.25),
            0.022,
            dark_metal
        )


func create_pipeline() -> void:
    create_pipe(
        Vector3(-8, 1.5, -5.5),
        Vector3(8, 1.5, -5.5),
        0.18,
        steel
    )

    create_pipe(
        Vector3(-8, 1.5, -5.5),
        Vector3(-8, 0.8, -5.5),
        0.18,
        steel
    )

    for x in [-5.0, 3.0, 8.0]:
        create_pipe(
            Vector3(x, 1.5, -5.5),
            Vector3(x, 1.5, -1.5),
            0.12,
            steel
        )

        create_box(
            Vector3(x, 1.05, -5.5),
            Vector3(0.16, 0.9, 0.16),
            dark_metal
        )


func create_pump(base: Vector3) -> void:
    create_box(
        base + Vector3.UP * 0.12,
        Vector3(1.5, 0.24, 0.9),
        concrete
    )

    create_box(
        base + Vector3.UP * 0.5,
        Vector3(0.9, 0.6, 0.65),
        blue
    )

    create_cylinder(
        base + Vector3(0.65, 0.5, 0),
        0.35,
        0.55,
        blue
    )

    create_pipe(
        base + Vector3(0, 0.8, 0),
        base + Vector3(0, 0.9, -1.0),
        0.12,
        steel
    )


func create_pipe(
    start: Vector3,
    end: Vector3,
    radius: float,
    material: Material
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = start.distance_to(end)
    mesh.radial_segments = 6
    mesh.rings = 0

    var visual := add_mesh(
        mesh,
        (start + end) * 0.5,
        material
    )

    visual.quaternion = Quaternion(
        Vector3.UP,
        (end - start).normalized()
    )


func create_cylinder(
    position_value: Vector3,
    radius: float,
    height: float,
    material: Material,
    collision: bool = false
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 20
    mesh.rings = 0

    var visual := add_mesh(mesh, position_value, material)

    if collision:
        var shape := CylinderShape3D.new()
        shape.radius = radius
        shape.height = height
        add_collision(visual, shape)


func create_box(
    position_value: Vector3,
    size_value: Vector3,
    material: Material,
    collision: bool = false
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size_value

    var visual := add_mesh(mesh, position_value, material)

    if collision:
        var shape := BoxShape3D.new()
        shape.size = size_value
        add_collision(visual, shape)


func add_collision(
    visual: MeshInstance3D,
    shape: Shape3D
) -> void:
    var body := StaticBody3D.new()
    visual.add_child(body)

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


func add_mesh(
    mesh: Mesh,
    position_value: Vector3,
    material: Material
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    root.add_child(visual)
    visual.position = position_value

    return visual


func create_batches() -> void:
    var groups: Dictionary = {}

    for child in root.get_children():
        if not child is MeshInstance3D:
            continue

        var visual := child as MeshInstance3D

        # Preserve meshes containing physical collisions.
        if visual.get_child_count() > 0:
            continue

        var material := visual.material_override

        if not groups.has(material):
            groups[material] = []

        groups[material].append(visual)

    for material in groups:
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)

        for visual in groups[material]:
            var source := visual.mesh as Mesh
            surface.append_from(source, 0, visual.transform)

        surface.set_material(material)
        var combined := surface.commit()

        var merged := MeshInstance3D.new()
        merged.name = "StorageGeometryBatch"
        merged.mesh = combined
        merged.material_override = material
        merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        root.add_child(merged)

        for visual in groups[material]:
            visual.free()
