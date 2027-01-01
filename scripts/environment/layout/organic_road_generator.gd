extends RefCounted

const Layout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt.tres"
)


func generate(city: Node3D) -> void:
    var root := Node3D.new()
    root.name = "OrganicResidentialRoads"
    city.add_child(root)

    var material := ASPHALT.duplicate() as StandardMaterial3D
    material.uv1_scale = Vector3.ONE
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var vertex_offset := 0

    for index in range(Layout.ROUTES.size()):
        var points := Layout.get_road_samples(index)
        var half_width := Layout.ROAD_WIDTH * 0.5
        var distance := 0.0

        for i in range(points.size()):
            var previous := points[maxi(i - 1, 0)]
            var next := points[mini(i + 1, points.size() - 1)]

            var direction := (next - previous).normalized()
            var side := direction.cross(Vector3.UP)

            var center := points[i]
            center.y = 0.012

            if i > 0:
                distance += points[i].distance_to(points[i - 1])

            var local_half_width: float = half_width

            if index == 1:
                var remaining := center.distance_to(
                    Vector3(86.0, 0.012, 18.0)
                )

                var transition := 1.0 - smoothstep(
                    0.0, 12.0, remaining
                )

                local_half_width = lerpf(
                    half_width, 4.0, transition
                )

                center.y = lerpf(
                    0.012, 0.05, transition
                )

                if i == points.size() - 1:
                    side = Vector3.BACK

            surface.set_uv(Vector2(0, distance / 2.0))
            surface.add_vertex(center - side * local_half_width)

            surface.set_uv(Vector2(local_half_width, distance / 2.0))
            surface.add_vertex(center + side * local_half_width)

        for i in range(points.size() - 1):
            var a := vertex_offset + i * 2
            var b := a + 1
            var c := a + 2
            var d := a + 3

            for vertex in [a, b, c, b, d, c]:
                surface.add_index(vertex)

        vertex_offset += points.size() * 2

    for junction in [
        Vector2(48, -29),
        Vector2(64, 32),
        Vector2(76, -18)
    ]:
        vertex_offset = add_junction(
            surface,
            junction,
            Layout.ROAD_WIDTH * 0.5,
            vertex_offset
        )

    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = "ResidentialRoadSurface"
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    if "--preview-residential-sidewalks" in OS.get_cmdline_user_args():
        preload(
            "res://scripts/environment/layout/residential_sidewalk_generator.gd"
        ).new().generate(root)


    print("[OrganicRoads] Routes generated: ", Layout.ROUTES.size())


func add_junction(
    surface: SurfaceTool,
    position_value: Vector2,
    radius: float,
    vertex_offset: int
) -> int:
    const SEGMENTS := 24

    var center := Vector3(
        position_value.x,
        0.013,
        position_value.y
    )

    surface.set_uv(Vector2(center.x, center.z) / 2.0)
    surface.add_vertex(center)

    for i in range(SEGMENTS):
        var angle := TAU * float(i) / SEGMENTS

        var point := center + Vector3(
            cos(angle) * radius,
            0.0,
            sin(angle) * radius
        )

        surface.set_uv(Vector2(point.x, point.z) / 2.0)
        surface.add_vertex(point)

    for i in range(SEGMENTS):
        surface.add_index(vertex_offset)
        surface.add_index(vertex_offset + 1 + i)
        surface.add_index(
            vertex_offset + 1 + (i + 1) % SEGMENTS
        )

    return vertex_offset + SEGMENTS + 1
