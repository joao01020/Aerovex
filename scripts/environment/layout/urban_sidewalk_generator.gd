extends RefCounted

const Geometry = preload(
    "res://scripts/environment/layout/urban_corner_geometry.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const HEIGHT := 0.20
const UV_REFERENCE_SIZE := 28.0


func generate(city: Node3D, origin: Vector3) -> void:
    var center := Vector2(origin.x, origin.z)
    var polygons := Geometry.get_pavement_polygons(center)

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for polygon in polygons:
        add_top(surface, polygon, center)
        add_sides(surface, polygon)

    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = "UrbanCurvedSidewalk"
    visual.mesh = surface.commit()
    visual.material_override = CONCRETE
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    city.add_child(visual)
    visual.create_trimesh_collision()

    print("[UrbanSidewalk] Generated: ", center)


func add_top(
    surface: SurfaceTool,
    polygon: PackedVector2Array,
    center: Vector2
) -> void:
    var indices := Geometry2D.triangulate_polygon(polygon)

    for i in range(0, indices.size(), 3):
        var a := polygon[indices[i]]
        var b := polygon[indices[i + 1]]
        var c := polygon[indices[i + 2]]

        if (b - a).cross(c - a) < 0.0:
            var temporary := b
            b = c
            c = temporary

        for point in [a, b, c]:
            surface.set_uv(
                (point - center) / UV_REFERENCE_SIZE
                + Vector2(0.5, 0.5)
            )
            surface.set_smooth_group(-1)
            surface.add_vertex(
                Vector3(point.x, HEIGHT, point.y)
            )


func add_sides(
    surface: SurfaceTool,
    polygon: PackedVector2Array
) -> void:
    for i in range(polygon.size()):
        var a := polygon[i]
        var b := polygon[(i + 1) % polygon.size()]

        if Geometry2D.is_polygon_clockwise(polygon):
            var temporary := a
            a = b
            b = temporary

        var length := a.distance_to(b)

        var p0 := Vector3(a.x, 0.0, a.y)
        var p1 := Vector3(b.x, 0.0, b.y)
        var p2 := Vector3(b.x, HEIGHT, b.y)
        var p3 := Vector3(a.x, HEIGHT, a.y)

        var points := [p0, p1, p2, p0, p2, p3]

        var uvs := [
            Vector2(0, 0),
            Vector2(length, 0),
            Vector2(length, HEIGHT),
            Vector2(0, 0),
            Vector2(length, HEIGHT),
            Vector2(0, HEIGHT)
        ]

        for j in range(6):
            surface.set_uv(
                uvs[j] / UV_REFERENCE_SIZE
            )
            surface.set_smooth_group(-1)
            surface.add_vertex(points[j])
