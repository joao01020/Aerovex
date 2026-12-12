extends RefCounted

const HEIGHT := 1.6
const POST_SPACING := 2.4
const ENTRANCE_WIDTH := 1.4

const TEXTURE = preload(
    "res://assets/textures/environment/residential_fence/fence_color_alpha.png"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const RoadLayout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

var root: Node3D
var material := StandardMaterial3D.new()
var posts: Array[Transform3D] = []
var post_positions: Array[Vector3] = []


func generate(
    city: Node3D,
    origin: Vector3,
    door_x: float
) -> void:
    root = Node3D.new()
    root.name = "ResidentialFence"
    city.add_child(root)

    material.albedo_texture = TEXTURE
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    material.alpha_scissor_threshold = 0.4
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.roughness = 0.9
    material.metallic = 0.15
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    var left := origin.x - 5.5
    var right := origin.x + 5.5
    var front := origin.z - 5.5
    var rear := origin.z + 5.5

    var entrance_left := door_x - ENTRANCE_WIDTH * 0.5
    var entrance_right := door_x + ENTRANCE_WIDTH * 0.5

    create_segment(
        Vector3(left, 0.02, front),
        Vector3(entrance_left, 0.02, front)
    )

    create_segment(
        Vector3(entrance_right, 0.02, front),
        Vector3(right, 0.02, front)
    )

    create_segment(
        Vector3(left, 0.02, front),
        Vector3(left, 0.02, rear)
    )

    create_segment(
        Vector3(right, 0.02, front),
        Vector3(right, 0.02, rear)
    )

    create_segment(
        Vector3(left, 0.02, rear),
        Vector3(right, 0.02, rear)
    )

    create_post_batch()

    print("[ResidentialFence] Generated at ", origin)


func create_segment(a: Vector3, b: Vector3) -> void:
    var length := a.distance_to(b)
    var count := maxi(1, ceili(length / POST_SPACING))

    for i in range(count):
        var start := a.lerp(b, float(i) / float(count))
        var end := a.lerp(b, float(i + 1) / float(count))

        if not is_clear(start, end):
            continue

        create_panel(start, end)
        create_post(start)
        create_post(end)


func is_clear(a: Vector3, b: Vector3) -> bool:
    var count := maxi(1, ceili(a.distance_to(b) / 0.25))

    for i in range(count + 1):
        var point := a.lerp(b, float(i) / float(count))

        if RoadLayout.distance_to_road(point) < 4.5:
            return false

    return true


func create_panel(a: Vector3, b: Vector3) -> void:
    var length := a.distance_to(b)
    var direction := (b - a).normalized()
    var angle := atan2(-direction.z, direction.x)

    var panel_material := material.duplicate() as StandardMaterial3D
    panel_material.uv1_scale = Vector3(length / HEIGHT, 1.0, 1.0)

    var mesh := QuadMesh.new()
    mesh.size = Vector2(length, HEIGHT)

    var visual := MeshInstance3D.new()
    visual.name = "FencePanel"
    visual.mesh = mesh
    visual.material_override = panel_material
    visual.position = (a + b) * 0.5 + Vector3.UP * HEIGHT * 0.5
    visual.rotation.y = angle
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(visual)

    var body := StaticBody3D.new()
    body.position = visual.position
    body.rotation.y = angle
    root.add_child(body)

    var shape := BoxShape3D.new()
    shape.size = Vector3(length, HEIGHT, 0.08)

    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)


func create_post(point: Vector3) -> void:
    for existing in post_positions:
        if existing.distance_to(point) < 0.05:
            return

    post_positions.append(point)

    posts.append(
        Transform3D(
            Basis.IDENTITY.scaled(Vector3(0.14, 1.75, 0.14)),
            point + Vector3.UP * 0.875
        )
    )


func create_post_batch() -> void:
    if posts.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = CONCRETE

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = posts.size()

    for i in range(posts.size()):
        batch.set_instance_transform(i, posts[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = "ConcreteFencePosts"
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(visual)
