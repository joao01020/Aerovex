extends RefCounted


func build_mesh(
    provider: RefCounted,
    bounds: Rect2,
    grid_step: float
) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var columns := maxi(
        1, roundi(bounds.size.x / grid_step)
    )

    var rows := maxi(
        1, roundi(bounds.size.y / grid_step)
    )

    var step_x := bounds.size.x / float(columns)
    var step_z := bounds.size.y / float(rows)

    for z in range(rows + 1):
        for x in range(columns + 1):
            var px := bounds.position.x + float(x) * step_x
            var pz := bounds.position.y + float(z) * step_z

            var height := float(
                provider.call("get_height", px, pz)
            )

            surface.set_uv(
                Vector2(px / 90.0, pz / 90.0)
            )

            surface.add_vertex(
                Vector3(px, height, pz)
            )

    var stride := columns + 1

    for z in range(rows):
        for x in range(columns):
            var a := z * stride + x
            var b := a + 1
            var c := a + stride
            var d := c + 1

            surface.add_index(a)
            surface.add_index(b)
            surface.add_index(c)

            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(c)

    surface.generate_normals()

    return surface.commit()


func create_chunk(
    provider: RefCounted,
    bounds: Rect2,
    grid_step: float,
    material: Material
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    visual.mesh = build_mesh(
        provider,
        bounds,
        grid_step
    )

    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    return visual
