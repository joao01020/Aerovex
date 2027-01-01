extends RefCounted

const Layout = preload(
    "res://scripts/environment/layout/urban_road_layout.gd"
)

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt_weathered.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const GRASS = preload(
    "res://assets/materials/environment/park_ground.tres"
)

const SEGMENTS := 48
const CURVE_STEPS := 6
const ARC_STEPS := 8
const ROAD_Y := 0.035
const CURB_TOP := 0.20
const CURB_WIDTH := 0.22


func generate(city: Node3D) -> void:
    if city.has_node("UrbanRoundabout"):
        return

    var root := Node3D.new()
    root.name = "UrbanRoundabout"
    city.add_child(root)

    var center := Layout.ROUNDABOUT_CENTER
    var outer := Layout.ROUNDABOUT_OUTER_RADIUS
    var inner := Layout.ROUNDABOUT_INNER_RADIUS
    root.position = Vector3(center.x, 0.0, center.y)

    var road_material := ASPHALT.duplicate() as ShaderMaterial
    road_material.set_shader_parameter(
        "base_uv_scale", Vector2(1.5926, 1.0)
    )

    var corner := create_corner_path(
        outer, Layout.PRIMARY_ROAD_WIDTH * 0.5
    )

    # The southern road was removed; the remaining three arms stay connected.
    var south_corner := create_corner_path(
        outer, Layout.PRIMARY_ROAD_WIDTH * 0.5, true
    )
    var southwest_corner := PackedVector2Array()
    for i in range(south_corner.size() - 1, -1, -1):
        var point := south_corner[i]
        southwest_corner.append(Vector2(point.y, point.x))

    var road := SurfaceTool.new()
    road.begin(Mesh.PRIMITIVE_TRIANGLES)

    var curb := SurfaceTool.new()
    curb.begin(Mesh.PRIMITIVE_TRIANGLES)

    for quadrant in range(4):
        var angle := float(quadrant) * PI * 0.5

        # Three openings align with the remaining grid streets.
        # Only the local junction is changed; the streets remain intact.
        var edge := PackedVector2Array()
        var quadrant_corner := corner
        if quadrant == 0:
            quadrant_corner = south_corner
        elif quadrant == 1:
            quadrant_corner = southwest_corner

        if quadrant != 1:
            edge.append(Vector2(outer + 4.0, 0.0).rotated(angle))
        for point in quadrant_corner:
            edge.append(point.rotated(angle))
        if quadrant != 0:
            edge.append(Vector2(0.0, outer + 4.0).rotated(angle))

        for i in range(edge.size() - 1):
            var a := edge[i]
            var b := edge[i + 1]
            var p0 := to_3d(a.normalized() * inner, ROAD_Y)
            var p1 := to_3d(a, ROAD_Y)
            var p2 := to_3d(b, ROAD_Y)
            var p3 := to_3d(b.normalized() * inner, ROAD_Y)
            add_triangle(road, p0, p1, p2)
            add_triangle(road, p0, p2, p3)

        if quadrant >= 2:
            append_corner_curb(curb, corner, angle)

    add_surface(root, "UrbanRoundaboutRoad", road, road_material)
    add_surface(root, "UrbanRoundaboutOuterCurb", curb, CONCRETE)

    # A single mesh follows the southern arc and the straight street.
    # The eastern end meets the football court pavement at X = 58.
    var walkway_path := PackedVector2Array()
    walkway_path.append(Vector2(58.0 - center.x, 4.0))
    walkway_path.append_array(south_corner)
    for i in range(south_corner.size() - 2, -1, -1):
        var point := south_corner[i]
        walkway_path.append(Vector2(-point.x, point.y))
    walkway_path.append(Vector2(-86.0 - center.x, 4.0))

    var walkway := SurfaceTool.new()
    walkway.begin(Mesh.PRIMITIVE_TRIANGLES)
    append_corner_curb(walkway, walkway_path, 0.0, Layout.SIDEWALK_WIDTH)
    var sidewalk := add_surface(root, "UrbanCurvedSidewalk", walkway, CONCRETE)
    sidewalk.create_trimesh_collision()

    # One simple cylinder collider for the central island.
    create_solid_disk(
        root, "UrbanRoundaboutCurb",
        inner, CURB_TOP, CONCRETE, true
    )
    create_solid_disk(
        root, "UrbanRoundaboutIsland",
        inner - 0.26, CURB_TOP + 0.01, GRASS, false
    )

    # Use the existing species factory and LOD manager. The lawn top
    # matches the other urban tree beds, so use the normal ground origin.
    var generator_rng := city.get("rng") as RandomNumberGenerator
    if city.has_method("create_tree"):
        var saved_state: int = 0
        if generator_rng != null:
            saved_state = generator_rng.state
        city.call("create_tree", Vector3(center.x, 0.0, center.y), "ipe_amarelo")
        if generator_rng != null:
            generator_rng.state = saved_state

    print("[SouthernAccessV3] Center: ", center)
    print("[SouthernAccessV3] Curved approaches: 3 | Central tree: ipe_amarelo")
    print("[SouthernAccessV3] Sidewalk to football court | Static geometry; no per-frame updates")


func create_corner_path(
    radius: float,
    half_width: float,
    closed_end: bool = false
) -> PackedVector2Array:
    # The quadratic transitions are tangent to both the straight road
    # edge and the circular arc. Reflect the same corner for consistency.
    var theta := deg_to_rad(30.0)
    var start := Vector2(radius + 4.0, half_width)
    var tangent_point := Vector2(cos(theta), sin(theta)) * radius
    var control := Vector2(
        tangent_point.x + (tangent_point.y - half_width) * tan(theta),
        half_width
    )
    var entry := PackedVector2Array()
    for i in range(CURVE_STEPS + 1):
        var t := float(i) / float(CURVE_STEPS)
        entry.append(start.lerp(control, t).lerp(
            control.lerp(tangent_point, t), t
        ))

    var result := entry.duplicate()
    for i in range(1, ARC_STEPS + 1):
        var last_angle := PI * 0.5 if closed_end else PI * 0.5 - theta
        var angle := lerpf(theta, last_angle, float(i) / float(ARC_STEPS))
        result.append(Vector2(cos(angle), sin(angle)) * radius)

    if closed_end:
        # Exact shared endpoint on the southern symmetry axis.
        result[result.size() - 1] = Vector2(0.0, radius)
        return result

    for i in range(entry.size() - 2, -1, -1):
        var point := entry[i]
        result.append(Vector2(point.y, point.x))

    return result


func append_corner_curb(
    surface: SurfaceTool,
    points: PackedVector2Array,
    angle: float,
    width: float = CURB_WIDTH
) -> void:
    var outer_points := PackedVector2Array()
    for i in range(points.size()):
        var previous := points[maxi(0, i - 1)]
        var next := points[mini(points.size() - 1, i + 1)]
        var direction := (next - previous).normalized()
        var outward := Vector2(direction.y, -direction.x)
        outer_points.append(points[i] + outward * width)

    for i in range(points.size() - 1):
        var a := points[i].rotated(angle)
        var b := points[i + 1].rotated(angle)
        var c := outer_points[i].rotated(angle)
        var d := outer_points[i + 1].rotated(angle)

        var at := to_3d(a, CURB_TOP)
        var bt := to_3d(b, CURB_TOP)
        var ct := to_3d(c, CURB_TOP)
        var dt := to_3d(d, CURB_TOP)
        var ab := to_3d(a, ROAD_Y)
        var bb := to_3d(b, ROAD_Y)
        var cb := to_3d(c, ROAD_Y)
        var db := to_3d(d, ROAD_Y)

        # Top, inner wall, and outer wall, in a single mesh.
        add_triangle(surface, at, ct, dt)
        add_triangle(surface, at, dt, bt)
        add_triangle(surface, ab, at, bt)
        add_triangle(surface, ab, bt, bb)
        add_triangle(surface, cb, db, dt)
        add_triangle(surface, cb, dt, ct)


func to_3d(point: Vector2, height: float) -> Vector3:
    return Vector3(point.x, height, point.y)


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    var face := (b - a).cross(c - a).abs()
    for point in [a, b, c]:
        var uv := Vector2(point.x, point.z)
        if face.y < 0.00001:
            # Vertical faces need non-degenerate UVs for tangent generation.
            uv = Vector2(point.z, point.y) if face.x > face.z else Vector2(point.x, point.y)
        surface.set_uv(uv / 2.0)
        surface.add_vertex(point)


func add_surface(
    parent: Node3D,
    surface_name: String,
    surface: SurfaceTool,
    material: Material
) -> MeshInstance3D:
    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    return visual


func create_solid_disk(
    parent: Node3D,
    surface_name: String,
    radius: float,
    height: float,
    material: Material,
    collision: bool
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = SEGMENTS
    mesh.rings = 0

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
    visual.position.y = height * 0.5

    if collision:
        var body := StaticBody3D.new()
        body.name = "IslandCollision"
        visual.add_child(body)

        var shape := CylinderShape3D.new()
        shape.radius = radius
        shape.height = height

        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)
