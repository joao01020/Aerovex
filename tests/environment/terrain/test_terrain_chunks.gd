extends SceneTree

const Builder = preload(
    "res://scripts/environment/terrain/terrain_chunk_builder.gd"
)

var passed := 0
var failed := 0

const NORMAL_TOLERANCE: float = 0.0002

var reference_normals: Dictionary = {}
var max_normal_error: float = 0.0
var missing_normals: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func collect_triangles(
    mesh: ArrayMesh,
    reference: bool = false
) -> Dictionary:
    var arrays := mesh.surface_get_arrays(0)

    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

    var triangles: Dictionary = {}

    for i in range(0, indices.size(), 3):
        var key: Array = []

        for offset in range(3):
            var index := indices[i + offset]

            var vertex_key := [
                vertices[index],
                uvs[index]
            ]

            key.append(vertex_key)

            if reference:
                reference_normals[vertex_key] = normals[index]
            elif reference_normals.has(vertex_key):
                var expected_normal: Vector3 = reference_normals[vertex_key]

                max_normal_error = maxf(
                    max_normal_error,
                    expected_normal.distance_to(normals[index])
                )
            else:
                missing_normals += 1

        triangles[key] = int(triangles.get(key, 0)) + 1

    return triangles


func run_tests() -> void:
    var terrain := Node3D.new()

    terrain.set_script(
        load("res://scripts/environment/terrain_generator.gd")
    )

    root.add_child(terrain)

    var original := terrain.get_node_or_null(
        "TerrainMesh"
    ) as MeshInstance3D

    check(original != null, "Original terrain exists")

    if original == null:
        terrain.free()
        quit(1)
        return

    var mesh := original.mesh as ArrayMesh

    var chunks := await Builder.build(
        mesh,
        1000.0,
        200.0
    )

    check(chunks.size() == 25, "Expected chunk count")

    var expected := collect_triangles(mesh, true)
    var actual: Dictionary = {}

    var triangle_count := 0
    var valid_chunks := true

    for chunk in chunks:
        var bounds := chunk.get_aabb()

        if bounds.size.x > 204.01 or bounds.size.z > 204.01:
            valid_chunks = false

        var triangles := collect_triangles(chunk)

        for key in triangles:
            var count := int(triangles[key])
            actual[key] = int(actual.get(key, 0)) + count
            triangle_count += count

    check(valid_chunks, "Spatial chunk bounds preserved")

    check(
        actual == expected,
        "Exact triangle positions and UVs preserved"
    )

    print("[Diagnostic] Maximum normal error: ", max_normal_error)

    check(
        missing_normals == 0
        and max_normal_error <= NORMAL_TOLERANCE,
        "Normal precision preserved"
    )

    check(
        triangle_count == 124988,
        "Expected terrain triangle count"
    )

    check(
        (await Builder.build(mesh, 1000.0, 0.0)).is_empty(),
        "Reject invalid chunk size"
    )

    terrain.free()

    print("")
    print("===== TERRAIN CHUNK TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
