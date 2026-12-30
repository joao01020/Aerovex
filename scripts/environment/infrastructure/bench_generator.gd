extends RefCounted

const PLACEMENTS := [
    Vector4(-9.5, 0.2, -5.8, 0.0),
    Vector4(3.5, 0.2, -7.8, 0.0),
    Vector4(8.0, 0.2, 6.3, PI),
    Vector4(-42.5, 0.26, 62.0, PI * 0.5),
    Vector4(-26.0, 0.26, 79.3, PI),
    Vector4(8.0, 0.26, 64.2, -PI * 0.5)
]

var wood_transforms: Array[Transform3D] = []
var wood_colors: Array[Color] = []
var metal_transforms: Array[Transform3D] = []

var city: Node3D


func generate(owner: Node3D) -> void:
    city = owner

    var rng := RandomNumberGenerator.new()
    rng.seed = 827193

    for placement in PLACEMENTS:
        var origin := Vector3(
            placement.x,
            placement.y,
            placement.z
        )

        var rotation_basis := Basis(
            Vector3.UP,
            placement.w
        )

        var tint := Color("#c4a17e").darkened(
            rng.randf_range(0.0, 0.18)
        )

        create_bench(origin, rotation_basis, tint)

    create_batches()

    city.set_meta(
        "street_bench_placements",
        PLACEMENTS
    )

    spawn_camila()
    if city.has_method("startup_render_checkpoint"):
        await city.call("startup_render_checkpoint", true)
    spawn_daniel()
    if city.has_method("startup_render_checkpoint"):
        await city.call("startup_render_checkpoint", true)

    print("[Benches] Central plaza: 3 | Parks: 3 | Total: 6")


func create_bench(
    origin: Vector3,
    rotation_basis: Basis,
    tint: Color
) -> void:

    # Wooden seat.
    for i in range(5):
        add_wood(
            origin,
            rotation_basis,
            Vector3(0, 0.45, -0.20 + i * 0.10),
            Vector3(1.8, 0.055, 0.085),
            tint
        )

    # Wooden backrest.
    for i in range(3):
        add_wood(
            origin,
            rotation_basis,
            Vector3(0, 0.60 + i * 0.105, -0.25),
            Vector3(1.8, 0.085, 0.045),
            tint
        )

    # Metal supports.
    for x in [-0.65, 0.65]:
        for z in [-0.18, 0.18]:
            add_metal(
                origin,
                rotation_basis,
                Vector3(x, 0.21, z),
                Vector3(0.065, 0.42, 0.065)
            )

        add_metal(
            origin,
            rotation_basis,
            Vector3(x, 0.405, 0),
            Vector3(0.075, 0.065, 0.48)
        )

        add_metal(
            origin,
            rotation_basis,
            Vector3(x, 0.63, -0.29),
            Vector3(0.065, 0.48, 0.065)
        )

        # Armrest.
        add_metal(
            origin,
            rotation_basis,
            Vector3(x, 0.65, -0.015),
            Vector3(0.075, 0.055, 0.48)
        )

        add_metal(
            origin,
            rotation_basis,
            Vector3(x, 0.54, 0.18),
            Vector3(0.055, 0.22, 0.055)
        )

    create_collision(origin, rotation_basis)


func add_wood(
    origin: Vector3,
    rotation_basis: Basis,
    offset: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    wood_transforms.append(
        Transform3D(
            rotation_basis * Basis.IDENTITY.scaled(size_value),
            origin + rotation_basis * offset
        )
    )

    wood_colors.append(color)


func add_metal(
    origin: Vector3,
    rotation_basis: Basis,
    offset: Vector3,
    size_value: Vector3
) -> void:
    metal_transforms.append(
        Transform3D(
            rotation_basis * Basis.IDENTITY.scaled(size_value),
            origin + rotation_basis * offset
        )
    )


func create_collision(
    origin: Vector3,
    rotation_basis: Basis
) -> void:
    var body := StaticBody3D.new()
    body.name = "BenchCollision"
    city.add_child(body)
    body.transform = Transform3D(rotation_basis, origin)

    add_collision_shape(
        body,
        Vector3(0, 0.24, 0),
        Vector3(1.8, 0.48, 0.48)
    )

    add_collision_shape(
        body,
        Vector3(0, 0.65, -0.25),
        Vector3(1.8, 0.40, 0.08)
    )


func add_collision_shape(
    body: StaticBody3D,
    offset: Vector3,
    size_value: Vector3
) -> void:
    var shape := BoxShape3D.new()
    shape.size = size_value

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    collision.position = offset


func create_batches() -> void:
    var wood := preload(
        "res://assets/materials/environment/furniture_wood.tres"
    ).duplicate() as StandardMaterial3D

    wood.normal_enabled = false
    wood.roughness = 0.9
    wood.vertex_color_use_as_albedo = true
    wood.texture_filter = 3

    var metal := preload(
        "res://assets/materials/environment/streetlight_metal.tres"
    ).duplicate() as StandardMaterial3D

    metal.albedo_color = Color("#45494b")
    metal.roughness = 0.85

    create_batch(
        "BenchWoodBatch",
        wood,
        wood_transforms,
        wood_colors
    )

    create_batch(
        "BenchMetalBatch",
        metal,
        metal_transforms,
        []
    )


func create_batch(
    batch_name: String,
    material: Material,
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = not colors.is_empty()
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for i in range(transforms.size()):
        batch.set_instance_transform(i, transforms[i])

        if not colors.is_empty():
            batch.set_instance_color(i, colors[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    city.add_child(visual)


func spawn_camila() -> void:
    if city.has_node("CamilaSeat"):
        return

    var bench_index := 1

    var placement: Vector4 = PLACEMENTS[bench_index]

    var origin := Vector3(
        placement.x,
        placement.y,
        placement.z
    )

    var rotation_basis := Basis(
        Vector3.UP,
        placement.w
    )

    var marker := Marker3D.new()
    marker.name = "CamilaSeat"

    city.add_child(marker)

    marker.transform = Transform3D(
        rotation_basis,
        origin + rotation_basis * Vector3(
            -0.25,
            0.0,
            0.0
        )
    )

    var packed := load(
        "res://scenes/npcs/npc_camila.tscn"
    ) as PackedScene

    if packed == null:
        push_error("[Camila] Scene not found.")
        return

    var camila := packed.instantiate() as Node3D

    marker.add_child(camila)

    print("[Camila] Bench index: ", bench_index)
    print("[Camila] Position: ", marker.global_position)

func spawn_daniel() -> void:
    if city.has_node("DanielSeat"):
        return

    var bench_index := 2

    var placement: Vector4 = PLACEMENTS[bench_index]

    var origin := Vector3(
        placement.x,
        placement.y,
        placement.z
    )

    var rotation_basis := Basis(
        Vector3.UP,
        placement.w
    )

    var packed := load(
        "res://scenes/npcs/npc_daniel.tscn"
    ) as PackedScene

    if packed == null:
        push_error("[Daniel] Scene not found.")
        return

    var marker := Marker3D.new()

    marker.name = "DanielSeat"

    city.add_child(marker)

    marker.transform = Transform3D(
        rotation_basis,
        origin
    )

    var daniel := packed.instantiate() as Node3D

    marker.add_child(daniel)

    print("[Daniel] Bench index: ", bench_index)
    print("[Daniel] Position: ", marker.global_position)
