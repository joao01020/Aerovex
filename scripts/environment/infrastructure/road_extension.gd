extends RefCounted

const OverpassLayout = preload(
    "res://scripts/environment/infrastructure/railway_overpass_layout.gd"
)


const AvenueLayout = preload(
    "res://scripts/environment/infrastructure/western_avenue_layout.gd"
)

const RoadsideGuardrail = preload(
    "res://scripts/environment/infrastructure/roadside_guardrail.gd"
)

const ViaductGenerator = preload(
    "res://scripts/environment/infrastructure/viaduct_generator.gd"
)

const RoadLayout = preload(
    "res://scripts/environment/infrastructure/road_layout.gd"
)

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const METAL = preload(
    "res://assets/materials/environment/streetlight_metal.tres"
)

var root: Node3D
var terrain: Node3D

var asphalt_material: StandardMaterial3D
var marking_material := StandardMaterial3D.new()

var rail_transforms: Array[Transform3D] = []
var marking_transforms: Array[Transform3D] = []


func generate(city: Node3D) -> void:
    terrain = city.get_parent().get_node_or_null("Terrain")

    if not is_instance_valid(terrain):
        push_error("[RoadExtension] Terrain unavailable")
        return

    root = Node3D.new()
    root.name = "WesternRoadExtension"
    city.add_child(root)

    asphalt_material = ASPHALT.duplicate() as StandardMaterial3D
    asphalt_material.uv1_scale = Vector3.ONE
    asphalt_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    marking_material.albedo_color = Color("#d4bd65")
    marking_material.roughness = 1.0

    for index in range(RoadLayout.ROUTES.size()):
        if index == 2:
            continue

        create_road(index)
        if city.has_method("startup_render_checkpoint"):
            await city.call("startup_render_checkpoint")

    create_western_avenue()
    if city.has_method("startup_render_checkpoint"):
        await city.call("startup_render_checkpoint")
    create_railway_overpass()
    if city.has_method("startup_render_checkpoint"):
        await city.call("startup_render_checkpoint")

    create_batch(
        "RoadGuardrails",
        rail_transforms,
        METAL
    )

    create_batch(
        "RoadMarkings",
        marking_transforms,
        marking_material
    )

    print("[RoadExtension] Curved roads generated: ", RoadLayout.ROUTES.size())


func create_road(index: int) -> void:
    var profile = terrain.call("get_road_profile", index)
    var points: Array[Vector3] = profile.points
    var distances: Array[float] = profile.distances
    var length: float = profile.length

    create_surface(
        "CurvedRoad_%d" % index,
        points,
        distances,
        4.0,
        0.0,
        asphalt_material,
        true
    )

    if index == 1:
        ViaductGenerator.new().generate(
            root, terrain, points, distances
        )

    if index == 3:
        RoadsideGuardrail.new().generate(
            root, points, distances
        )

    for i in range(points.size() - 1):
        var point := points[i]
        var next := points[i + 1]
        var direction := (next - point).normalized()

        if i % 4 == 0:
            add_aligned_box(
                marking_transforms,
                (point + next) * 0.5 + Vector3.UP * 0.025,
                direction,
                Vector3(0.15, 0.015, 0.85)
            )

        if index == 1:
            var elevation := RoadLayout.viaduct_height(
                distances[i]
            )

            if elevation > 1.5:
                create_guardrail(points, i)


    print(
        "[RoadExtension] Route ",
        index,
        " | Length: ",
        snappedf(length, 0.1),
        " meters"
    )


func get_side(
    points: Array[Vector3],
    index: int
) -> Vector3:
    var previous := points[maxi(index - 1, 0)]
    var next := points[mini(index + 1, points.size() - 1)]

    var direction := next - previous
    direction.y = 0.0

    return direction.normalized().cross(Vector3.UP)


func create_surface(
    surface_name: String,
    points: Array[Vector3],
    distances: Array[float],
    half_width: float,
    vertical_offset: float,
    material: Material,
    collision: bool,
    reverse: bool = false
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(points.size()):
        var side := get_side(points, i)
        var center := points[i] + Vector3.UP * vertical_offset

        surface.set_uv(Vector2(0.0, distances[i] / 2.0))
        surface.add_vertex(center - side * half_width)

        surface.set_uv(Vector2(half_width, distances[i] / 2.0))
        surface.add_vertex(center + side * half_width)

    for i in range(points.size() - 1):
        var a := i * 2
        var b := a + 1
        var c := a + 2
        var d := a + 3

        if reverse:
            for vertex in [a, b, c, b, d, c]:
                surface.add_index(vertex)
        else:
            for vertex in [a, c, b, b, c, d]:
                surface.add_index(vertex)

    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    if collision:
        visual.create_trimesh_collision()


func create_guardrail(
    points: Array[Vector3],
    index: int,
    half_width: float = 4.0
) -> void:
    var point := points[index]
    var next := points[index + 1]

    var start_side := get_side(points, index)
    var end_side := get_side(points, index + 1)

    for sign_value in [-1.0, 1.0]:
        var a: Vector3 = point + start_side * sign_value * (half_width + 0.12)
        var b: Vector3 = next + end_side * sign_value * (half_width + 0.12)

        var direction := (b - a).normalized()
        var horizontal := Vector3(
            direction.x, 0.0, direction.z
        ).normalized()

        add_aligned_box(
            rail_transforms,
            a + Vector3.UP * 0.5,
            horizontal,
            Vector3(0.10, 1.0, 0.10)
        )

        add_aligned_box(
            rail_transforms,
            (a + b) * 0.5 + Vector3.UP * 0.85,
            direction,
            Vector3(0.12, 0.16, a.distance_to(b) + 0.02)
        )


func add_aligned_box(
    transforms: Array[Transform3D],
    position: Vector3,
    direction: Vector3,
    size: Vector3
) -> void:
    var basis := Basis.looking_at(
        direction,
        Vector3.UP
    )

    transforms.append(
        Transform3D(
            basis.scaled_local(size),
            position
        )
    )


func create_batch(
    batch_name: String,
    transforms: Array[Transform3D],
    material: Material
) -> void:
    if transforms.is_empty():
        return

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
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)


func create_western_avenue() -> void:
    var points: Array[Vector3] = []
    var distances: Array[float] = []

    var length := AvenueLayout.END_Z - AvenueLayout.START_Z

    for i in range(int(length) + 1):
        points.append(Vector3(
            AvenueLayout.CENTER_X,
            AvenueLayout.SURFACE_HEIGHT,
            AvenueLayout.START_Z + float(i)
        ))

        distances.append(float(i))

    create_surface(
        "WesternAvenue",
        points,
        distances,
        AvenueLayout.WIDTH * 0.5,
        0.0,
        asphalt_material,
        true
    )

    var white := StandardMaterial3D.new()
    white.albedo_color = Color("#d9d9d2")
    white.roughness = 1.0

    var white_markings: Array[Transform3D] = []
    var yellow_markings: Array[Transform3D] = []

    for i in range(int(length)):
        var z := AvenueLayout.START_Z + float(i)

        if AvenueLayout.near_junction(z):
            continue

        for offset in [-0.12, 0.12]:
            add_aligned_box(
                yellow_markings,
                Vector3(
                    AvenueLayout.CENTER_X + float(offset),
                    AvenueLayout.SURFACE_HEIGHT + 0.018,
                    z + 0.5
                ),
                Vector3.FORWARD,
                Vector3(0.10, 0.012, 1.0)
            )

        for side in [-1.0, 1.0]:
            add_aligned_box(
                white_markings,
                Vector3(
                    AvenueLayout.CENTER_X
                    + float(side) * (AvenueLayout.WIDTH * 0.5 - 0.30),
                    AvenueLayout.SURFACE_HEIGHT + 0.018,
                    z + 0.5
                ),
                Vector3.FORWARD,
                Vector3(0.12, 0.012, 1.0)
            )

        if i % 6 == 0:
            for offset in [-3.8, 3.8]:
                add_aligned_box(
                    white_markings,
                    Vector3(
                        AvenueLayout.CENTER_X + float(offset),
                        AvenueLayout.SURFACE_HEIGHT + 0.018,
                        z + 1.0
                    ),
                    Vector3.FORWARD,
                    Vector3(0.12, 0.012, 2.0)
                )

    create_batch(
        "AvenueLaneMarkings",
        white_markings,
        white
    )

    create_batch(
        "AvenueCenterMarkings",
        yellow_markings,
        marking_material
    )

    print("[WesternAvenue] Four road connections initialized.")


func smooth_road_profile(
    points: Array[Vector3]
) -> void:
    for iteration in range(12):
        var previous := points.duplicate()

        for i in range(1, points.size() - 1):
            var weight := smoothstep(
                0.0, 8.0, float(i)
            ) * smoothstep(
                0.0, 8.0,
                float(points.size() - 1 - i)
            )

            var average: float = (
                previous[i - 1].y
                + previous[i + 1].y
            ) * 0.5

            points[i].y = lerpf(
                previous[i].y,
                average,
                weight * 0.65
            )


func create_railway_overpass() -> void:
    var profile = terrain.call("get_overpass_profile")
    var points: Array[Vector3] = profile.points
    var distances: Array[float] = profile.distances
    var length: float = profile.length

    var half_width := OverpassLayout.WIDTH * 0.5

    var white := StandardMaterial3D.new()
    white.albedo_color = Color("#d9d9d2")
    white.roughness = 1.0

    var white_markings: Array[Transform3D] = []
    var yellow_markings: Array[Transform3D] = []

    # Asphalt deck.
    create_surface(
        "RailwayOverpassRoad",
        points,
        distances,
        half_width,
        0.0,
        asphalt_material,
        true
    )

    # Concrete underside.
    create_surface(
        "RailwayOverpassUnderside",
        points,
        distances,
        half_width,
        -0.65,
        CONCRETE,
        false,
        true
    )

    var structure: Array[Transform3D] = []

    for i in range(points.size() - 1):
        var a := points[i]
        var b := points[i + 1]
        var direction := (b - a).normalized()

        # Concrete edge beams.
        for side in [-1.0, 1.0]:
            var edge_a: Vector3 = (
                a + get_side(points, i)
                * float(side) * (half_width - 0.15)
            )

            var edge_b: Vector3 = (
                b + get_side(points, i + 1)
                * float(side) * (half_width - 0.15)
            )

            add_aligned_box(
                structure,
                (edge_a + edge_b) * 0.5
                - Vector3.UP * 0.30,
                (edge_b - edge_a).normalized(),
                Vector3(
                    0.30,
                    0.65,
                    edge_a.distance_to(edge_b) + 0.03
                )
            )

        if distances[i] >= 8.0 and distances[i + 1] <= length - 8.0:
            create_guardrail(points, i, half_width)

        # Continuous double yellow center line.
        for offset in [-0.12, 0.12]:
            add_overpass_marking(
                yellow_markings,
                points, i,
                float(offset), 0.10
            )

        # Continuous white edge lines.
        for side in [-1.0, 1.0]:
            add_overpass_marking(
                white_markings,
                points, i,
                float(side) * (half_width - 0.30),
                0.12
            )

        # Dashed white lane separators.
        if i % 6 < 2:
            for side in [-1.0, 1.0]:
                add_overpass_marking(
                    white_markings,
                    points, i,
                    float(side) * (half_width * 0.5 - 0.20),
                    0.12
                )

        # Keep pillars outside the railway corridor.
        if i % 16 != 0:
            continue

        if absf(a.x + 280.0) < 12.0:
            continue

        var ground := float(
            terrain.call("get_height", a.x, a.z)
        )

        var pillar_height := a.y - 0.65 - ground

        if pillar_height < 0.5:
            continue

        create_overpass_pillar(
            Vector3(
                a.x,
                ground + pillar_height * 0.5,
                a.z
            ),
            Vector3(1.4, pillar_height, 1.4)
        )

        add_aligned_box(
            structure,
            a - Vector3.UP * 0.85,
            direction,
            Vector3(OverpassLayout.WIDTH - 0.20, 0.40, 1.2)
        )

    create_batch(
        "RailwayOverpassStructure",
        structure,
        CONCRETE
    )

    create_batch(
        "OverpassWhiteMarkings",
        white_markings,
        white
    )

    create_batch(
        "OverpassYellowMarkings",
        yellow_markings,
        marking_material
    )

    print(
        "[RailwayOverpass] Length: ",
        snappedf(length, 0.1),
        " meters"
    )



func add_overpass_marking(
    transforms: Array[Transform3D],
    points: Array[Vector3],
    index: int,
    offset: float,
    width: float
) -> void:
    var a := points[index] + get_side(points, index) * offset
    var b := points[index + 1] + get_side(points, index + 1) * offset

    var length := a.distance_to(b)

    if length < 0.001:
        return

    add_aligned_box(
        transforms,
        (a + b) * 0.5 + Vector3.UP * 0.018,
        (b - a).normalized(),
        Vector3(width, 0.012, length)
    )


func create_overpass_pillar(
    center: Vector3,
    size: Vector3
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = CONCRETE

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)
    visual.position = center

    var body := StaticBody3D.new()
    visual.add_child(body)

    var shape := BoxShape3D.new()
    shape.size = size

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
