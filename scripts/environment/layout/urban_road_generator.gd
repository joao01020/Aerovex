extends RefCounted

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt_weathered.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const SAMPLE_DISTANCE := 0.75
const SIDEWALK_WIDTH := 1.8
const SIDEWALK_HEIGHT := 0.20

var terrain_sampler: Node3D


func create_curve(points: PackedVector2Array) -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = 0.25

    for i in range(points.size()):
        var previous := points[maxi(i - 1, 0)]
        var next := points[mini(i + 1, points.size() - 1)]

        var tangent := (next - previous) * 0.18
        var handle := Vector3(tangent.x, 0.0, tangent.y)

        curve.add_point(
            Vector3(points[i].x, 0.0, points[i].y),
            -handle,
            handle
        )

    return curve


func generate(
    parent: Node3D,
    points: PackedVector2Array,
    width: float = 8.0
) -> void:
    if points.size() < 2 or width <= 0.0:
        return

    terrain_sampler = null

    if parent.get_parent() != null:
        terrain_sampler = parent.get_parent().get_node_or_null(
            "Terrain"
        ) as Node3D

    var curve := create_curve(points)

    create_strip(
        parent, curve,
        -width * 0.5,
        width * 0.5,
        0.08,
        "UrbanRoadSurface",
        ASPHALT,
        true
    )

    create_strip(
        parent, curve,
        -width * 0.5 - SIDEWALK_WIDTH,
        -width * 0.5,
        SIDEWALK_HEIGHT,
        "UrbanSidewalkSurface",
        CONCRETE,
        true
    )

    create_strip(
        parent, curve,
        width * 0.5,
        width * 0.5 + SIDEWALK_WIDTH,
        SIDEWALK_HEIGHT,
        "UrbanSidewalkSurface",
        CONCRETE,
        true
    )


func create_strip(
    parent: Node3D,
    curve: Curve3D,
    left: float,
    right: float,
    height: float,
    surface_name: String,
    material: ShaderMaterial,
    collision: bool
) -> void:
    var length := curve.get_baked_length()

    if length < 0.01:
        return

    var count := maxi(1, ceili(length / SAMPLE_DISTANCE))
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(count):
        var d0 := length * float(i) / float(count)
        var d1 := length * float(i + 1) / float(count)

        var a := edge_point(curve, d0, left, height)
        var b := edge_point(curve, d0, right, height)
        var c := edge_point(curve, d1, right, height)
        var d := edge_point(curve, d1, left, height)

        add_triangle(surface, a, b, c)
        add_triangle(surface, a, c, d)

        if surface_name == "UrbanSidewalkSurface":
            add_sidewalk_wall(surface, a, d, false)
            add_sidewalk_wall(surface, b, c, true)

    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = surface.commit()

    var local_material := material.duplicate() as ShaderMaterial

    if surface_name == "UrbanRoadSurface":
        local_material.set_shader_parameter(
            "base_uv_scale", Vector2(0.8, 0.5)
        )
    else:
        local_material.set_shader_parameter(
            "base_uv_scale", Vector2(1.2, 0.8)
        )

    visual.material_override = local_material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual, true)

    if collision:
        visual.create_trimesh_collision()


func edge_point(
    curve: Curve3D,
    distance: float,
    offset: float,
    height: float
) -> Vector3:
    var length := curve.get_baked_length()
    var point := curve.sample_baked(distance)

    var before := curve.sample_baked(
        maxf(0.0, distance - 0.1)
    )

    var after := curve.sample_baked(
        minf(length, distance + 0.1)
    )

    var direction := (after - before).normalized()
    var normal := Vector3(-direction.z, 0, direction.x)

    var vertex := point + normal * offset

    if is_instance_valid(terrain_sampler):
        if terrain_sampler.has_method("get_height"):
            vertex.y = sample_terrain_mesh_height(
                vertex.x, vertex.z
            )

    vertex.y += height
    return vertex


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    if (b - a).cross(c - a).y > 0.0:
        var temporary := b
        b = c
        c = temporary

    for point in [a, b, c]:
        surface.set_normal(Vector3.UP)
        surface.set_uv(Vector2(point.x, point.z))
        surface.add_vertex(point)


func sample_terrain_mesh_height(x: float, z: float) -> float:
    var size := float(terrain_sampler.get("terrain_size"))
    var resolution := int(terrain_sampler.get("resolution"))

    if size <= 0.0 or resolution <= 0:
        return float(terrain_sampler.call("get_height", x, z))

    var step := size / float(resolution)
    var half := size * 0.5

    var gx := clampf((x + half) / step, 0.0, float(resolution))
    var gz := clampf((z + half) / step, 0.0, float(resolution))

    var ix := mini(floori(gx), resolution - 1)
    var iz := mini(floori(gz), resolution - 1)

    var u := gx - float(ix)
    var v := gz - float(iz)

    var x0 := float(ix) * step - half
    var z0 := float(iz) * step - half

    var a := float(terrain_sampler.call("get_height", x0, z0))
    var b := float(terrain_sampler.call("get_height", x0 + step, z0))
    var c := float(terrain_sampler.call("get_height", x0, z0 + step))
    var d := float(terrain_sampler.call(
        "get_height", x0 + step, z0 + step
    ))

    if u + v <= 1.0:
        return a + (b - a) * u + (c - a) * v

    return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func add_sidewalk_wall(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    reverse: bool
) -> void:
    var bottom_a := a - Vector3.UP * 0.45
    var bottom_b := b - Vector3.UP * 0.45

    var vertices: Array[Vector3]

    if reverse:
        vertices = [
            a, bottom_a, b,
            b, bottom_a, bottom_b
        ]
    else:
        vertices = [
            a, b, bottom_a,
            b, bottom_b, bottom_a
        ]

    var length := a.distance_to(b)

    for i in range(vertices.size()):
        var point := vertices[i]

        var u := 0.0
        if point.is_equal_approx(b) or point.is_equal_approx(bottom_b):
            u = length

        surface.set_uv(Vector2(u, point.y))
        surface.add_vertex(point)
