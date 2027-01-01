extends RefCounted

const Layout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const WIDTH := 1.8
const HEIGHT := 0.17
const ROAD_HEIGHT := 0.012
const LOWER_EDGE := -0.26

# Preserve the central and industrial roads.
const LIMITS := Rect2(
    22.0, -50.0, 64.0, 100.0
)


func generate(parent: Node3D) -> void:
    if parent.has_node("UrbanSidewalkSurface_Residential"):
        return

    var roads: Array[PackedVector2Array] = []

    for index in range(Layout.ROUTES.size()):
        merge_polygon(
            roads,
            create_road_polygon(index)
        )

    # Match the existing asphalt junctions.
    for junction in [
        Vector2(48, -29),
        Vector2(64, 32),
        Vector2(76, -18)
    ]:
        var disk := PackedVector2Array()

        for i in range(24):
            var angle := TAU * float(i) / 24.0

            disk.append(
                junction
                + Vector2(cos(angle), sin(angle))
                * Layout.ROAD_WIDTH * 0.5
            )

        merge_polygon(roads, disk)

    if roads.size() != 1:
        push_warning(
            "[ResidentialSidewalks] Road union unavailable."
        )
        return

    var road := roads[0]

    var expanded := Geometry2D.offset_polygon(
        road,
        WIDTH,
        Geometry2D.JOIN_ROUND
    )

    if expanded.is_empty():
        return

    var boundary := PackedVector2Array([
        LIMITS.position,
        Vector2(LIMITS.end.x, LIMITS.position.y),
        LIMITS.end,
        Vector2(LIMITS.position.x, LIMITS.end.y)
    ])

    var outer: Array[PackedVector2Array] = []
    var inner: Array[PackedVector2Array] = []

    for polygon in expanded:
        outer.append_array(
            Geometry2D.intersect_polygons(
                polygon, boundary
            )
        )

    inner.append_array(
        Geometry2D.intersect_polygons(
            road, boundary
        )
    )

    var contours: Array[PackedVector2Array] = []
    contours.append_array(outer)
    contours.append_array(inner)

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var bands := build_top(surface, contours)

    if bands == 0:
        return

    for polygon in inner:
        build_wall(
            surface,
            polygon,
            ROAD_HEIGHT,
            true
        )

    for polygon in outer:
        build_wall(
            surface,
            polygon,
            LOWER_EDGE,
            false
        )

    surface.generate_tangents()

    var material := CONCRETE.duplicate() as ShaderMaterial

    material.set_shader_parameter(
        "base_uv_scale",
        Vector2(1.2, 0.8)
    )

    var visual := MeshInstance3D.new()

    visual.name = "UrbanSidewalkSurface_Residential"
    visual.mesh = surface.commit()
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    visual.create_trimesh_collision()

    print(
        "[ResidentialSidewalks] Generated",
        " | Sections: ", bands,
        " | Width: ", WIDTH
    )


func create_road_polygon(index: int) -> PackedVector2Array:
    var points := Layout.get_road_samples(index)

    var left := PackedVector2Array()
    var right := PackedVector2Array()

    for i in range(points.size()):
        var previous := points[maxi(i - 1, 0)]
        var next := points[mini(i + 1, points.size() - 1)]

        var direction := (next - previous).normalized()
        var side := direction.cross(Vector3.UP)

        var center := points[i]
        var half_width := Layout.ROAD_WIDTH * 0.5

        # Preserve the original avenue transition.
        if index == 1:
            var remaining := Vector2(
                center.x, center.z
            ).distance_to(Vector2(86.0, 18.0))

            var transition := 1.0 - smoothstep(
                0.0, 12.0, remaining
            )

            half_width = lerpf(
                half_width, 4.0, transition
            )

            if i == points.size() - 1:
                side = Vector3.BACK

        var a := center - side * half_width
        var b := center + side * half_width

        left.append(Vector2(a.x, a.z))
        right.append(Vector2(b.x, b.z))

    right.reverse()
    left.append_array(right)

    return left


func merge_polygon(
    polygons: Array[PackedVector2Array],
    polygon: PackedVector2Array
) -> void:
    var result := polygon
    var index := 0

    while index < polygons.size():
        var merged := Geometry2D.merge_polygons(
            polygons[index],
            result
        )

        if merged.size() == 1:
            result = merged[0]
            polygons.remove_at(index)
            index = 0
        else:
            index += 1

    polygons.append(result)


func build_top(
    surface: SurfaceTool,
    contours: Array[PackedVector2Array]
) -> int:
    var levels: Array[float] = []

    for polygon in contours:
        for point in polygon:
            levels.append(point.y)

    levels.sort()

    var sections := 0

    for i in range(levels.size() - 1):
        var z0 := levels[i]
        var z1 := levels[i + 1]

        if z1 - z0 < 0.0001:
            continue

        var middle := (z0 + z1) * 0.5

        var crossings: Array[Vector3] = []

        for polygon in contours:
            for j in range(polygon.size()):
                var a := polygon[j]
                var b := polygon[(j + 1) % polygon.size()]

                if (
                    middle <= minf(a.y, b.y)
                    or middle >= maxf(a.y, b.y)
                ):
                    continue

                var x0 := edge_x(a, b, z0)
                var x1 := edge_x(a, b, z1)

                crossings.append(
                    Vector3(
                        (x0 + x1) * 0.5,
                        x0,
                        x1
                    )
                )

        crossings.sort_custom(
            func(a: Vector3, b: Vector3) -> bool:
                return a.x < b.x
        )

        for j in range(0, crossings.size() - 1, 2):
            var left := crossings[j]
            var right := crossings[j + 1]

            if right.x - left.x < 0.0001:
                continue

            add_quad(
                surface,
                Vector3(left.y, HEIGHT, z0),
                Vector3(right.y, HEIGHT, z0),
                Vector3(right.z, HEIGHT, z1),
                Vector3(left.z, HEIGHT, z1),
                Vector3.UP
            )

            sections += 1

    return sections


func edge_x(a: Vector2, b: Vector2, z: float) -> float:
    return lerpf(
        a.x,
        b.x,
        inverse_lerp(a.y, b.y, z)
    )


func build_wall(
    surface: SurfaceTool,
    polygon: PackedVector2Array,
    bottom: float,
    inner: bool
) -> void:
    var signed_area := 0.0

    for i in range(polygon.size()):
        signed_area += polygon[i].cross(
            polygon[(i + 1) % polygon.size()]
        )

    var winding := 1.0 if signed_area > 0.0 else -1.0

    for i in range(polygon.size()):
        var a := polygon[i]
        var b := polygon[(i + 1) % polygon.size()]

        # Keep the existing road connections open.
        if is_boundary_edge(a, b):
            continue

        var direction := (b - a).normalized()

        var normal := Vector3(
            direction.y,
            0.0,
            -direction.x
        ) * winding

        if inner:
            normal = -normal

        add_quad(
            surface,
            Vector3(a.x, HEIGHT, a.y),
            Vector3(b.x, HEIGHT, b.y),
            Vector3(b.x, bottom, b.y),
            Vector3(a.x, bottom, a.y),
            normal
        )


func is_boundary_edge(a: Vector2, b: Vector2) -> bool:
    for x in [LIMITS.position.x, LIMITS.end.x]:
        if (
            absf(a.x - x) < 0.001
            and absf(b.x - x) < 0.001
        ):
            return true

    for z in [LIMITS.position.y, LIMITS.end.y]:
        if (
            absf(a.y - z) < 0.001
            and absf(b.y - z) < 0.001
        ):
            return true

    return false


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    normal: Vector3
) -> void:
    var cross := (c - a).cross(b - a)

    if cross.length_squared() < 0.00000001:
        return

    if cross.dot(normal) < 0.0:
        var temporary := b
        b = c
        c = temporary

    for point in [a, b, c]:
        var uv := Vector2(point.x, point.z)

        if absf(normal.y) < 0.5:
            uv = Vector2(
                point.x if absf(normal.z) > 0.5 else point.z,
                point.y
            )

        surface.set_normal(normal)
        surface.set_uv(uv * 0.5)
        surface.add_vertex(point)


func add_quad(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    d: Vector3,
    normal: Vector3
) -> void:
    add_triangle(surface, a, b, c, normal)
    add_triangle(surface, a, c, d, normal)
