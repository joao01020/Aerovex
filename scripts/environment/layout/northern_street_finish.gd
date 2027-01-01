extends RefCounted

const AvenueLayout = preload(
    "res://scripts/environment/infrastructure/western_avenue_layout.gd"
)

const Profile = preload(
    "res://scripts/environment/infrastructure/road_profile.gd"
)

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const ROAD_HEIGHT := 0.12
const SIDEWALK_WIDTH := 1.8
const CURB_HEIGHT := 0.15

var sampler


func generate(
    city: Node3D,
    footprints: Array[PackedVector2Array],
    routes: Array,
    terrain_sampler
) -> void:
    sampler = terrain_sampler

    var root := Node3D.new()
    root.name = "NorthernStreetFinish"
    city.add_child(root)

    var sidewalks := SurfaceTool.new()
    sidewalks.begin(Mesh.PRIMITIVE_TRIANGLES)

    var openings: Array[Dictionary] = []

    for route in routes:
        var route_name := str(route["name"])

        if route_name not in ["NorthMain", "MarketStreet"]:
            continue

        var spec := make_connection(route)

        if not validate_connection(spec):
            print(
                "[NorthernConnections] Rejected: ",
                route_name
            )
            continue

        build_connection(
            root, sidewalks, spec
        )

        openings.append(spec)

    for polygon in footprints:
        build_flat_sidewalk(
            sidewalks, polygon, openings
        )

    finish_mesh(
        root,
        sidewalks,
        "NorthernSidewalkSurface",
        CONCRETE
    )

    print(
        "[NorthernConnections] Approved: ",
        openings.size(),
        " / 2"
    )


func edge_vertex(
    points: Array[Vector3],
    index: int
) -> Vector3:
    var previous := points[maxi(index - 1, 0)]
    var next := points[
        mini(index + 1, points.size() - 1)
    ]

    var direction := next - previous
    direction.y = 0.0

    var side := direction.normalized().cross(
        Vector3.UP
    )

    if side.z > 0.0:
        side = -side

    return points[index] + side * 4.0


func profile_edge(
    profile: Profile,
    distance: float
) -> Vector3:
    for i in range(profile.distances.size() - 1):
        if distance <= profile.distances[i + 1]:
            var t := inverse_lerp(
                profile.distances[i],
                profile.distances[i + 1],
                distance
            )

            return edge_vertex(
                profile.points, i
            ).lerp(
                edge_vertex(profile.points, i + 1),
                clampf(t, 0.0, 1.0)
            )

    return edge_vertex(
        profile.points,
        profile.points.size() - 1
    )


func make_connection(route: Dictionary) -> Dictionary:
    var original: Curve3D = sampler.create_curve(
        PackedVector2Array(route["points"])
    )

    var start := original.sample_baked(0.0)

    var direction := (
        start - original.sample_baked(0.1)
    ).normalized()

    var end := Vector3(
        -237.0,
        AvenueLayout.SURFACE_HEIGHT,
        -101.0
    )

    var end_direction := Vector3.LEFT
    var profile: Profile = null
    var station := 0.0

    if str(route["name"]) == "NorthMain":
        profile = sampler.terrain_sampler.call(
            "get_road_profile", 0
        )

        var nearest := INF
        var nearest_index := 0

        for i in range(profile.points.size()):
            var difference := absf(
                profile.points[i].x + 133.0
            )

            if difference < nearest:
                nearest = difference
                nearest_index = i

        station = profile.distances[nearest_index]
        end = profile_edge(profile, station)

        end_direction = (
            profile.points[nearest_index] - end
        ).normalized()

    var target := Vector3(end.x, 0.0, end.z)
    var length := start.distance_to(target)

    var curve := Curve3D.new()
    curve.bake_interval = 0.25

    curve.add_point(
        start,
        Vector3.ZERO,
        direction * length / 3.0
    )

    curve.add_point(
        target,
        -end_direction * length / 3.0,
        Vector3.ZERO
    )

    return {
        "name": str(route["name"]),
        "curve": curve,
        "width": float(route["width"]),
        "start": Vector2(start.x, start.z),
        "direction": Vector2(direction.x, direction.z),
        "end": end,
        "end_direction": end_direction,
        "profile": profile,
        "station": station
    }


func ramp_point(
    spec: Dictionary,
    distance: float,
    offset: float
) -> Vector3:
    var curve: Curve3D = spec["curve"]
    var length := curve.get_baked_length()
    var t := clampf(distance / length, 0.0, 1.0)

    var point := curve.sample_baked(distance)

    var direction := (
        curve.sample_baked(minf(length, distance + 0.1))
        - curve.sample_baked(maxf(0.0, distance - 0.1))
    ).normalized()

    var side := Vector3(
        -direction.z, 0.0, direction.x
    )

    point += side * offset

    var endpoint: Vector3 = spec["end"]
    var end_direction: Vector3 = spec["end_direction"]

    var end_side := Vector3(
        -end_direction.z, 0.0, end_direction.x
    )

    var nominal := endpoint + end_side * offset
    var terminal := nominal

    var profile: Profile = spec["profile"]

    if profile != null:
        terminal = profile_edge(
            profile,
            float(spec["station"]) + offset
        )

    var correction := terminal - nominal
    correction.y = 0.0

    point += correction * smoothstep(0.75, 1.0, t)

    point.y = lerpf(
        ROAD_HEIGHT,
        terminal.y,
        smoothstep(0.0, 1.0, t)
    )

    if t >= 0.99999:
        return terminal

    return point


func ground_height(point: Vector3) -> float:
    return sampler.sample_terrain_mesh_height(
        point.x, point.z
    )


func validate_connection(spec: Dictionary) -> bool:
    var curve: Curve3D = spec["curve"]
    var length := curve.get_baked_length()
    var steps := maxi(1, ceili(length * 2.0))
    var half := float(spec["width"]) * 0.5

    var previous := ramp_point(spec, 0.0, 0.0)
    var maximum_grade := 0.0

    for i in range(steps + 1):
        var distance := length * float(i) / float(steps)
        var center := ramp_point(spec, distance, 0.0)

        for offset in [
            -half, -half * 0.5,
            0.0,
            half * 0.5, half
        ]:
            var point := ramp_point(
                spec, distance, float(offset)
            )

            if ground_height(point) > point.y + 0.04:
                print(
                    "[NorthernConnections] Terrain conflict: ",
                    point
                )
                return false

        if i > 0:
            var horizontal := Vector2(
                center.x - previous.x,
                center.z - previous.z
            ).length()

            if horizontal > 0.001:
                maximum_grade = maxf(
                    maximum_grade,
                    absf(center.y - previous.y) / horizontal
                )

        previous = center

    print(
        "[NorthernConnections] ",
        spec["name"],
        " | Length: ", length,
        " | Grade: ", maximum_grade * 100.0, "%"
    )

    return maximum_grade <= 0.08


func build_connection(
    root: Node3D,
    sidewalks: SurfaceTool,
    spec: Dictionary
) -> void:
    var curve: Curve3D = spec["curve"]
    var length := curve.get_baked_length()
    var steps := maxi(1, ceili(length * 2.0))
    var half := float(spec["width"]) * 0.5

    var road := SurfaceTool.new()
    road.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(steps):
        var d0 := length * float(i) / float(steps)
        var d1 := length * float(i + 1) / float(steps)

        for column in range(8):
            var left := lerpf(
                -half, half, float(column) / 8.0
            )

            var right := lerpf(
                -half, half, float(column + 1) / 8.0
            )

            add_quad(
                road,
                ramp_point(spec, d0, left),
                ramp_point(spec, d0, right),
                ramp_point(spec, d1, right),
                ramp_point(spec, d1, left)
            )

        for side in [-1.0, 1.0]:
            var edge := half * float(side)

            # Gradually terminate sidewalks at existing roads.
            var taper0 := smoothstep(
                0.0, 3.0, length - d0
            )

            var taper1 := smoothstep(
                0.0, 3.0, length - d1
            )

            var a := ramp_point(spec, d0, edge)
            var b := ramp_point(spec, d1, edge)

            a.y += CURB_HEIGHT * taper0
            b.y += CURB_HEIGHT * taper1

            var c := ramp_point(
                spec, d1,
                edge + float(side) * SIDEWALK_WIDTH * taper1
            )

            var d := ramp_point(
                spec, d0,
                edge + float(side) * SIDEWALK_WIDTH * taper0
            )

            c.y += CURB_HEIGHT * taper1
            d.y += CURB_HEIGHT * taper0

            add_quad(sidewalks, a, b, c, d)

            var lower_c := Vector3(
                c.x, minf(c.y, ground_height(c)), c.z
            )

            var lower_d := Vector3(
                d.x, minf(d.y, ground_height(d)), d.z
            )

            add_quad(
                sidewalks, d, c, lower_c, lower_d
            )

    finish_mesh(
        root,
        road,
        "NorthernRoadConnection_" + str(spec["name"]),
        ASPHALT
    )


func opening_at(
    point: Vector2,
    openings: Array[Dictionary]
) -> Dictionary:
    for entry in openings:
        var start: Vector2 = entry["start"]
        var direction: Vector2 = entry["direction"]

        var lateral := Vector2(
            -direction.y, direction.x
        )

        var delta := point - start

        if (
            absf(delta.dot(direction)) < 0.08
            and absf(delta.dot(lateral))
                <= float(entry["width"]) * 0.5 + 0.15
        ):
            return entry

    return {}


func build_flat_sidewalk(
    surface: SurfaceTool,
    polygon: PackedVector2Array,
    openings: Array[Dictionary]
) -> void:
    var area := 0.0

    for i in range(polygon.size()):
        area += polygon[i].cross(
            polygon[(i + 1) % polygon.size()]
        )

    var winding := 1.0 if area > 0.0 else -1.0
    var outer := PackedVector2Array()

    for i in range(polygon.size()):
        var a := polygon[
            (i - 1 + polygon.size()) % polygon.size()
        ]

        var b := polygon[i]
        var c := polygon[
            (i + 1) % polygon.size()
        ]

        var e0 := (b - a).normalized()
        var e1 := (c - b).normalized()

        var n0 := Vector2(e0.y, -e0.x) * winding
        var n1 := Vector2(e1.y, -e1.x) * winding

        var miter := (n0 + n1).normalized()

        var offset := SIDEWALK_WIDTH / maxf(
            0.5, miter.dot(n1)
        )

        var point := b + miter * offset

        var opening := opening_at(b, openings)

        if not opening.is_empty():
            var start: Vector2 = opening["start"]
            var direction: Vector2 = opening["direction"]
            var side := Vector2(-direction.y, direction.x)

            point = b + side * signf(
                (b - start).dot(side)
            ) * SIDEWALK_WIDTH

        outer.append(point)

    var height := ROAD_HEIGHT + CURB_HEIGHT

    for i in range(polygon.size()):
        var j := (i + 1) % polygon.size()

        var opening_a := opening_at(
            polygon[i], openings
        )

        var opening_b := opening_at(
            polygon[j], openings
        )

        if (
            not opening_a.is_empty()
            and not opening_b.is_empty()
            and opening_a["name"] == opening_b["name"]
        ):
            continue

        var a := Vector3(
            polygon[i].x, height, polygon[i].y
        )

        var b := Vector3(
            polygon[j].x, height, polygon[j].y
        )

        var c := Vector3(
            outer[j].x, height, outer[j].y
        )

        var d := Vector3(
            outer[i].x, height, outer[i].y
        )

        add_quad(surface, a, b, c, d)

        # Inner curb.
        add_quad(
            surface,
            a, b,
            b - Vector3.UP * CURB_HEIGHT,
            a - Vector3.UP * CURB_HEIGHT
        )

        # External sidewalk edge.
        add_quad(
            surface,
            d, c,
            Vector3(
                c.x, minf(c.y, ground_height(c)), c.z
            ),
            Vector3(
                d.x, minf(d.y, ground_height(d)), d.z
            )
        )


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    if (b - a).cross(c - a).length_squared() < 0.000001:
        return

    if (b - a).cross(c - a).y > 0.0:
        var temporary := b
        b = c
        c = temporary

    for point in [a, b, c]:
        surface.set_uv(Vector2(point.x, point.z) * 0.5)
        surface.add_vertex(point)


func add_quad(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    d: Vector3
) -> void:
    add_triangle(surface, a, b, c)
    add_triangle(surface, a, c, d)


func finish_mesh(
    parent: Node3D,
    surface: SurfaceTool,
    mesh_name: String,
    source_material: Material
) -> void:
    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = mesh_name
    visual.mesh = surface.commit()

    var material := source_material.duplicate() as Material

    if material is StandardMaterial3D:
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
        material.uv1_scale = Vector3.ONE

    elif material is ShaderMaterial:
        material.set_shader_parameter(
            "base_uv_scale",
            Vector2(1.2, 0.8)
        )

    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    if "--preview-north-collisions" in OS.get_cmdline_user_args():
        visual.create_trimesh_collision()

