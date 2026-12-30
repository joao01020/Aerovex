extends RefCounted


static func build(
    source: ArrayMesh,
    terrain_size: float,
    chunk_size: float,
    startup_tree: SceneTree = null
) -> Array[ArrayMesh]:
    var result: Array[ArrayMesh] = []

    if source == null or chunk_size <= 0.0:
        return result

    var arrays := source.surface_get_arrays(0)

    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

    var groups: Dictionary = {}
    var half := terrain_size * 0.5
    var dimension := ceili(terrain_size / chunk_size)

    var slice_started := Time.get_ticks_usec()
    for index in range(0, indices.size(), 3):
        if startup_tree != null and index % 1536 == 0 and Time.get_ticks_usec() - slice_started >= 6000:
            await startup_tree.process_frame
            slice_started = Time.get_ticks_usec()
        var a := indices[index]
        var b := indices[index + 1]
        var c := indices[index + 2]

        var center := (
            vertices[a] + vertices[b] + vertices[c]
        ) / 3.0

        var key := Vector2i(
            clampi(
                floori((center.x + half) / chunk_size),
                0, dimension - 1
            ),
            clampi(
                floori((center.z + half) / chunk_size),
                0, dimension - 1
            )
        )

        if not groups.has(key):
            groups[key] = []

        groups[key].append(a)
        groups[key].append(b)
        groups[key].append(c)

    for key in groups:
        if startup_tree != null and Time.get_ticks_usec() - slice_started >= 6000:
            await startup_tree.process_frame
            slice_started = Time.get_ticks_usec()
        var chunk_vertices := PackedVector3Array()
        var chunk_normals := PackedVector3Array()
        var chunk_uvs := PackedVector2Array()
        var chunk_indices := PackedInt32Array()

        var remap: Dictionary = {}

        for original_index in groups[key]:
            if not remap.has(original_index):
                remap[original_index] = chunk_vertices.size()

                chunk_vertices.append(vertices[original_index])
                chunk_normals.append(normals[original_index])
                chunk_uvs.append(uvs[original_index])

            chunk_indices.append(
                int(remap[original_index])
            )

        var chunk_arrays := []
        chunk_arrays.resize(Mesh.ARRAY_MAX)

        chunk_arrays[Mesh.ARRAY_VERTEX] = chunk_vertices
        chunk_arrays[Mesh.ARRAY_NORMAL] = chunk_normals
        chunk_arrays[Mesh.ARRAY_TEX_UV] = chunk_uvs
        chunk_arrays[Mesh.ARRAY_INDEX] = chunk_indices

        var mesh := ArrayMesh.new()

        mesh.add_surface_from_arrays(
            Mesh.PRIMITIVE_TRIANGLES,
            chunk_arrays
        )

        result.append(mesh)

    return result
