extends RefCounted

const METAL = preload(
    "res://assets/materials/environment/streetlight_metal.tres"
)

const OFFSET := 3.85
const HEIGHT := 0.80
const POST_SPACING := 3.0
const START_DISTANCE := 12.0

var root: Node3D
var post_transforms: Array[Transform3D] = []


func generate(
    parent: Node3D,
    points: Array[Vector3],
    distances: Array[float]
) -> void:
    root = Node3D.new()
    root.name = "RoadsideGuardrails"
    parent.add_child(root)

    var material := METAL.duplicate() as StandardMaterial3D
    material.albedo_color = Color("#a8adb0")
    material.metallic = 0.65
    material.roughness = 0.65
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    for side in [-1.0, 1.0]:
        create_rail(
            points, distances, float(side), material
        )

    create_posts(material)

    print("[Guardrail] Roadside barriers generated")


func get_side(
    points: Array[Vector3],
    index: int
) -> Vector3:
    var direction := (
        points[mini(index + 1, points.size() - 1)]
        - points[maxi(index - 1, 0)]
    )

    direction.y = 0.0

    return direction.normalized().cross(Vector3.UP)


func create_rail(
    points: Array[Vector3],
    distances: Array[float],
    side: float,
    material: Material
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var profile := PackedVector2Array([
        Vector2(0.00, -0.17),
        Vector2(-0.07, -0.12),
        Vector2(-0.07, -0.06),
        Vector2(0.00, 0.00),
        Vector2(-0.07, 0.06),
        Vector2(-0.07, 0.12),
        Vector2(0.00, 0.17)
    ])

    var last_post := -POST_SPACING

    for i in range(points.size() - 1):
        if distances[i] < START_DISTANCE:
            continue

        var normal_a := get_side(points, i) * side
        var normal_b := get_side(points, i + 1) * side

        var a := points[i] + normal_a * OFFSET
        var b := points[i + 1] + normal_b * OFFSET

        var height_a := get_rail_height(
            distances[i], distances[-1]
        )

        var height_b := get_rail_height(
            distances[i + 1], distances[-1]
        )

        for j in range(profile.size() - 1):
            var p := profile[j]
            var q := profile[j + 1]

            var v0 := a + normal_a * p.x \
                + Vector3.UP * (height_a + p.y)

            var v1 := a + normal_a * q.x \
                + Vector3.UP * (height_a + q.y)

            var v2 := b + normal_b * p.x \
                + Vector3.UP * (height_b + p.y)

            var v3 := b + normal_b * q.x \
                + Vector3.UP * (height_b + q.y)

            var vertices: Array[Vector3] = [
                v0, v1, v2, v1, v3, v2
            ]

            if side < 0.0:
                vertices = [
                    v0, v2, v1, v1, v2, v3
                ]

            for vertex in vertices:
                surface.set_uv(
                    Vector2(vertex.x + vertex.z, vertex.y)
                )
                surface.add_vertex(vertex)

        if distances[i] - last_post >= POST_SPACING:
            var post_height := height_a + 0.35

            var position := a \
                + normal_a * 0.06 \
                + Vector3.UP * (post_height * 0.5 - 0.35)

            var basis := Basis.IDENTITY.scaled(
                Vector3(0.12, post_height, 0.12)
            )

            post_transforms.append(
                Transform3D(basis, position)
            )

            last_post = distances[i]

    surface.generate_normals()

    var visual := MeshInstance3D.new()
    visual.name = "MetalBarrier"
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)
    visual.create_trimesh_collision()

    var body := visual.get_child(0) as StaticBody3D

    if body != null:
        for child in body.get_children():
            if child is CollisionShape3D:
                var shape := child.shape as ConcavePolygonShape3D

                if shape != null:
                    shape.backface_collision = true


func get_rail_height(
    distance: float,
    total_length: float
) -> float:
    var entrance := smoothstep(
        START_DISTANCE,
        START_DISTANCE + 4.0,
        distance
    )

    var exit := smoothstep(
        0.0,
        4.0,
        total_length - distance
    )

    return lerpf(0.22, HEIGHT, entrance * exit)


func create_posts(material: Material) -> void:
    if post_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = post_transforms.size()

    for i in range(post_transforms.size()):
        batch.set_instance_transform(
            i, post_transforms[i]
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "GuardrailPosts"
    visual.multimesh = batch
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)
