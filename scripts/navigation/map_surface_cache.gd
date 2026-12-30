extends RefCounted

var meshes: Array[Dictionary] = []


func build(surfaces: Array[Dictionary]) -> void:
    meshes.clear()

    var groups: Dictionary = {}

    for surface in surfaces:
        var color: Color = surface["color"]
        var layer: int = surface["layer"]
        var key := "%04d_%s" % [layer, color.to_html()]

        if not groups.has(key):
            groups[key] = {
                "vertices": PackedVector2Array(),
                "color": color
            }

        var vertices: PackedVector2Array = groups[key]["vertices"]
        vertices.append_array(surface["triangles"])
        groups[key]["vertices"] = vertices

    var keys := groups.keys()
    keys.sort()

    for key in keys:
        var group: Dictionary = groups[key]
        var vertices: PackedVector2Array = group["vertices"]

        if vertices.is_empty():
            continue

        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = vertices

        var mesh := ArrayMesh.new()

        mesh.add_surface_from_arrays(
            Mesh.PRIMITIVE_TRIANGLES,
            arrays,
            [],
            {},
            Mesh.ARRAY_FLAG_USE_2D_VERTICES
        )

        meshes.append({
            "mesh": mesh,
            "color": group["color"]
        })

    print("[MapSurfaceCache] Cached layers: ", meshes.size())
