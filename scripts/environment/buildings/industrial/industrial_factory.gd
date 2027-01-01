extends RefCounted

const FACTORY_POSITION := Vector3(36, 0, -72)

var concrete: Material
var metal: Material
var smoke_mesh: QuadMesh


func generate(
    city: Node3D,
    origin: Vector3,
    roof_height: float
) -> void:
    if origin.distance_to(FACTORY_POSITION) > 0.1:
        return

    concrete = preload(
        "res://assets/materials/environment/building_concrete.tres"
    )

    metal = preload(
        "res://assets/materials/environment/streetlight_metal.tres"
    )

    smoke_mesh = create_smoke_mesh()

    var factory := Node3D.new()
    factory.name = "IndustrialFactory"
    city.add_child(factory)
    factory.position = origin

    create_chimney(
        factory,
        Vector3(-5.0, roof_height, -3.0),
        5.5,
        0.55
    )

    create_chimney(
        factory,
        Vector3(-2.4, roof_height, -3.0),
        3.5,
        0.42
    )

    create_tank(
        factory,
        Vector3(2.0, roof_height, -3.0)
    )

    create_tank(
        factory,
        Vector3(5.0, roof_height, -3.0)
    )

    var vent := BoxMesh.new()
    vent.size = Vector3(1.2, 0.6, 1.2)

    for i in range(3):
        add_mesh(
            factory,
            vent,
            Vector3(-4 + i * 4, roof_height + 0.3, 3),
            metal
        )

    create_pipe(
        factory,
        Vector3(-5, roof_height + 1.15, -3),
        Vector3(5, roof_height + 1.15, -3),
        0.12
    )

    if "--disable-industrial-batching" not in OS.get_cmdline_user_args():
        var batcher = preload("res://scripts/environment/optimization/static_mesh_batcher.gd")
        var removed: int = batcher.merge_children(factory)
        print("[IndustrialFactory] Visuals removed: ", removed)

    print(
        "[IndustrialFactory] Initialized at: ",
        origin,
        " | Chimneys: 2 | Tanks: 2 | Smoke particles: 24"
    )


func create_chimney(
    parent: Node3D,
    base: Vector3,
    height: float,
    radius: float
) -> void:
    var shaft := CylinderMesh.new()
    shaft.bottom_radius = radius
    shaft.top_radius = radius * 0.78
    shaft.height = height
    shaft.radial_segments = 16
    shaft.rings = 0

    var body := add_mesh(
        parent,
        shaft,
        base + Vector3.UP * height * 0.5,
        concrete
    )

    var collision := StaticBody3D.new()
    body.add_child(collision)

    var shape := CollisionShape3D.new()
    var cylinder := CylinderShape3D.new()
    cylinder.radius = radius
    cylinder.height = height
    shape.shape = cylinder
    collision.add_child(shape)

    for fraction in [0.08, 0.35, 0.65, 0.98]:
        var ring_radius: float = lerpf(
            radius, radius * 0.78, fraction
        ) + 0.045

        var ring := CylinderMesh.new()
        ring.top_radius = ring_radius
        ring.bottom_radius = ring_radius
        ring.height = 0.10
        ring.radial_segments = 16
        ring.rings = 0

        add_mesh(
            parent,
            ring,
            base + Vector3.UP * height * fraction,
            metal
        )

    create_smoke(
        parent,
        base + Vector3.UP * (height + 0.2)
    )


func create_tank(
    parent: Node3D,
    base: Vector3
) -> void:
    var tank := CylinderMesh.new()
    tank.top_radius = 1.15
    tank.bottom_radius = 1.15
    tank.height = 3.0
    tank.radial_segments = 16
    tank.rings = 0

    add_mesh(
        parent,
        tank,
        base + Vector3.UP * 1.5,
        metal
    )

    var cap := SphereMesh.new()
    cap.radius = 1.15
    cap.height = 0.65
    cap.radial_segments = 16
    cap.rings = 6

    add_mesh(
        parent,
        cap,
        base + Vector3.UP * 3.0,
        metal
    )


func create_pipe(
    parent: Node3D,
    start: Vector3,
    end: Vector3,
    radius: float
) -> void:
    var pipe := CylinderMesh.new()
    pipe.top_radius = radius
    pipe.bottom_radius = radius
    pipe.height = start.distance_to(end)
    pipe.radial_segments = 8
    pipe.rings = 0

    var visual := add_mesh(
        parent,
        pipe,
        (start + end) * 0.5,
        metal
    )

    visual.quaternion = Quaternion(
        Vector3.UP,
        (end - start).normalized()
    )


func add_mesh(
    parent: Node3D,
    mesh: Mesh,
    position_value: Vector3,
    material: Material
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
    visual.position = position_value

    return visual


func create_smoke_mesh() -> QuadMesh:
    var resolution := 128

    var image := Image.create(
        resolution,
        resolution,
        false,
        Image.FORMAT_RGBA8
    )

    var noise := FastNoiseLite.new()
    noise.seed = 81923
    noise.frequency = 0.055
    noise.fractal_octaves = 3

    for y in range(resolution):
        for x in range(resolution):
            var uv := Vector2(x, y) / float(resolution - 1)
            var distance := (uv - Vector2(0.5, 0.5)).length() * 2.0
            var edge := 1.0 - smoothstep(0.15, 1.0, distance)

            var variation := (
                noise.get_noise_2d(x, y) * 0.5 + 0.5
            )

            var alpha := edge * lerpf(
                0.25, 1.0, variation
            )

            image.set_pixel(
                x, y,
                Color(1.0, 1.0, 1.0, alpha)
            )

    image.generate_mipmaps()

    var material := StandardMaterial3D.new()
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    material.vertex_color_use_as_albedo = true
    material.albedo_texture = ImageTexture.create_from_image(image)
    material.roughness = 1.0

    var mesh := QuadMesh.new()
    mesh.size = Vector2(1.6, 1.6)
    mesh.material = material

    return mesh


func create_smoke(
    parent: Node3D,
    position_value: Vector3
) -> void:
    var smoke := CPUParticles3D.new()

    smoke.name = "ChimneySmoke"
    smoke.emitting = false
    smoke.amount = 12
    smoke.lifetime = 10.0
    smoke.preprocess = 10.0
    smoke.fixed_fps = 15
    smoke.local_coords = false

    smoke.direction = Vector3(0.25, 1.0, 0.15).normalized()
    smoke.spread = 12.0

    smoke.gravity = Vector3(0.12, 0.03, 0.08)
    smoke.initial_velocity_min = 0.8
    smoke.initial_velocity_max = 1.5

    smoke.scale_amount_min = 0.8
    smoke.scale_amount_max = 1.4

    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([
        0.0, 0.12, 0.45, 1.0
    ])

    gradient.colors = PackedColorArray([
        Color(0.92, 0.92, 0.92, 0.0),
        Color(0.92, 0.92, 0.92, 0.55),
        Color(0.85, 0.85, 0.85, 0.32),
        Color(0.80, 0.80, 0.80, 0.0)
    ])

    smoke.color_ramp = gradient

    var growth := Curve.new()
    growth.add_point(Vector2(0.0, 0.45))
    growth.add_point(Vector2(1.0, 1.0))
    smoke.scale_amount_curve = growth

    smoke.mesh = smoke_mesh
    smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    smoke.visibility_range_end = 150.0

    parent.add_child(smoke)
    smoke.position = position_value
    smoke.emitting = true
