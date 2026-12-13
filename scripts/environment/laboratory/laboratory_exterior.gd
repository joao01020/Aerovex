extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const GATE_WIDTH := 7.0
const POST_SPACING := 2.0
const POST_WIDTH := 0.12
const RAIL_WIDTH := 0.08

var metal_transforms: Array[Transform3D] = []
var collision_body: StaticBody3D


func _ready() -> void:
    collision_body = StaticBody3D.new()
    collision_body.name = "PerimeterCollision"
    add_child(collision_body)

    create_perimeter()
    create_metal_batch()

    print("[LaboratoryExterior] Metal instances: ",
        metal_transforms.size())

    print("[LaboratoryExterior] Collision shapes: ",
        collision_body.get_child_count())


func create_perimeter() -> void:
    var half := Layout.SITE_SIZE * 0.5
    var gate_half := GATE_WIDTH * 0.5

    create_fence(
        Vector2(-half.x, -half.y),
        Vector2(half.x, -half.y)
    )

    create_fence(
        Vector2(-half.x, -half.y),
        Vector2(-half.x, half.y)
    )

    create_fence(
        Vector2(half.x, -half.y),
        Vector2(half.x, half.y)
    )

    create_fence(
        Vector2(-half.x, half.y),
        Vector2(-gate_half, half.y)
    )

    create_fence(
        Vector2(gate_half, half.y),
        Vector2(half.x, half.y)
    )


func create_fence(start: Vector2, finish: Vector2) -> void:
    var length := start.distance_to(finish)
    var count := ceili(length / POST_SPACING)
    var height := Layout.FENCE_HEIGHT
    var ground := Layout.SURFACE_HEIGHT

    for i in range(count + 1):
        var point := start.lerp(
            finish,
            float(i) / float(count)
        )

        add_metal(
            Vector3(point.x, ground + height * 0.5, point.y),
            Vector3(POST_WIDTH, height, POST_WIDTH)
        )

    var center := (start + finish) * 0.5
    var along_x := absf(finish.x - start.x) > 0.01

    for level in [0.2, 1.25, 2.4]:
        var size := Vector3(
            length if along_x else RAIL_WIDTH,
            RAIL_WIDTH,
            RAIL_WIDTH if along_x else length
        )

        add_metal(
            Vector3(center.x, ground + level, center.y),
            size
        )

    var bar_count := ceili(length / 0.20)

    for i in range(1, bar_count):
        var point := start.lerp(
            finish,
            float(i) / float(bar_count)
        )

        add_metal(
            Vector3(point.x, ground + height * 0.5, point.y),
            Vector3(0.035, height, 0.035)
        )

    var shape := BoxShape3D.new()
    shape.size = Vector3(
        length if along_x else 0.12,
        height,
        0.12 if along_x else length
    )

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collision_body.add_child(collider)

    collider.position = Vector3(
        center.x,
        ground + height * 0.5,
        center.y
    )


func add_metal(center: Vector3, size: Vector3) -> void:
    metal_transforms.append(
        Transform3D(
            Basis.IDENTITY.scaled(size),
            center
        )
    )


func create_metal_batch() -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#51595e")
    material.metallic = 0.6
    material.roughness = 0.65

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = metal_transforms.size()

    for i in range(metal_transforms.size()):
        multimesh.set_instance_transform(
            i,
            metal_transforms[i]
        )

    var batch := MultiMeshInstance3D.new()
    batch.name = "SecurityFenceBatch"
    batch.multimesh = multimesh
    batch.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(batch)
