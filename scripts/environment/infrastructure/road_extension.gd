extends RefCounted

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
        create_road(index)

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
    var curve := RoadLayout.create_curve(index)
    var length := curve.get_baked_length()
    var count := ceili(length / RoadLayout.SAMPLE_DISTANCE)

    var points: Array[Vector3] = []
    var distances: Array[float] = []

    for i in range(count + 1):
        var distance := minf(
            float(i) * RoadLayout.SAMPLE_DISTANCE,
            length
        )

        var point := curve.sample_baked(distance)

        var ground_height := float(
            terrain.call("get_base_height", point.x, point.z)
        )

        var transition := smoothstep(0.0, 8.0, distance)

        point.y = lerpf(
            0.006,
            ground_height + 0.08,
            transition
        )

        if index == 1:
            point.y += RoadLayout.viaduct_height(distance)

        points.append(point)
        distances.append(distance)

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
            for vertex in [a, c, b, b, c, d]:
                surface.add_index(vertex)
        else:
            for vertex in [a, b, c, b, d, c]:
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
    index: int
) -> void:
    var point := points[index]
    var next := points[index + 1]

    var start_side := get_side(points, index)
    var end_side := get_side(points, index + 1)

    for sign_value in [-1.0, 1.0]:
        var a: Vector3 = point + start_side * sign_value * 4.12
        var b: Vector3 = next + end_side * sign_value * 4.12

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
