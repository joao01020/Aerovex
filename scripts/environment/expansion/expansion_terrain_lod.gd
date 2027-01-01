extends RefCounted


static func build(source: ArrayMesh) -> ArrayMesh:
    if source.get_surface_count() != 1:
        return source

    var importer := ImporterMesh.new()

    importer.add_surface(
        Mesh.PRIMITIVE_TRIANGLES,
        source.surface_get_arrays(0)
    )

    importer.generate_lods(
        60.0,
        25.0,
        []
    )

    var result := importer.get_mesh()

    if result == null:
        return source

    return result
