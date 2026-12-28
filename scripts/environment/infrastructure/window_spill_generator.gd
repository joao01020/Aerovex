extends RefCounted


static func create_mesh(
    material: Material
) -> ArrayMesh:

    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)

    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
        # Wall illumination.
        Vector3(-1.13, -1.12, 0.006),
        Vector3( 1.13, -1.12, 0.006),
        Vector3( 1.13,  1.12, 0.006),
        Vector3(-1.13,  1.12, 0.006),

        # Ground illumination.
        Vector3(-0.72, -1.5, 0.06),
        Vector3( 0.72, -1.5, 0.06),
        Vector3( 1.25, -1.5, 1.80),
        Vector3(-1.25, -1.5, 1.80),
    ])

    arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
        Vector2(0, 0),
        Vector2(1, 0),
        Vector2(1, 1),
        Vector2(0, 1),

        Vector2(0, 0),
        Vector2(1, 0),
        Vector2(1, 1),
        Vector2(0, 1),
    ])

    arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([
        Vector2.ZERO,
        Vector2.ZERO,
        Vector2.ZERO,
        Vector2.ZERO,

        Vector2.RIGHT,
        Vector2.RIGHT,
        Vector2.RIGHT,
        Vector2.RIGHT,
    ])

    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([
        0, 1, 2,
        0, 2, 3,

        4, 5, 6,
        4, 6, 7,
    ])

    var mesh := ArrayMesh.new()

    mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    mesh.surface_set_material(0, material)

    mesh.custom_aabb = AABB(
        Vector3(-1.5, -4.0, -0.1),
        Vector3(3.0, 5.3, 2.1)
    )

    return mesh
