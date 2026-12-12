extends RefCounted

const PARK_INDEX := 4

const FIELD_WIDTH := 16.0
const FIELD_LENGTH := 23.0

const GOAL_WIDTH := 3.0
const GOAL_HEIGHT := 2.0
const GOAL_DEPTH := 1.1

const GROUND_HEIGHT := 0.28

var city: Node3D
var metal_transforms: Array[Transform3D] = []
var net_surface := SurfaceTool.new()


func generate(owner: Node3D, origin: Vector3) -> void:
    city = owner

    create_field(origin)

    net_surface.begin(Mesh.PRIMITIVE_LINES)

    for direction in [-1.0, 1.0]:
        create_goal(
            origin + Vector3(
                0,
                GROUND_HEIGHT,
                direction * FIELD_LENGTH * (430.0 / 1024.0)
            ),
            direction
        )

    create_metal_batch()
    create_net_mesh()

    print(
        "[FootballCourt] Position: ", origin,
        " | Goals: 2 | Weathered markings enabled"
    )


func create_field(origin: Vector3) -> void:
    var mesh := PlaneMesh.new()
    mesh.size = Vector2(FIELD_WIDTH, FIELD_LENGTH)

    var material := StandardMaterial3D.new()
    material.albedo_texture = preload(
        "res://assets/textures/environment/football_court/field_weathered.jpg"
    )
    material.roughness = 1.0
    material.texture_filter = 3

    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.name = "FootballField"
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    city.add_child(visual)
    visual.position = origin + Vector3.UP * GROUND_HEIGHT


func create_goal(origin: Vector3, direction: float) -> void:
    var half_width := GOAL_WIDTH * 0.5

    var left := origin + Vector3(-half_width, 0, 0)
    var right := origin + Vector3(half_width, 0, 0)

    var top_left := left + Vector3.UP * GOAL_HEIGHT
    var top_right := right + Vector3.UP * GOAL_HEIGHT

    var rear := Vector3(0, 0, direction * GOAL_DEPTH)

    add_tube(left, top_left, 0.045, true)
    add_tube(right, top_right, 0.045, true)
    add_tube(top_left, top_right, 0.045, true)

    add_tube(left, left + rear, 0.025)
    add_tube(right, right + rear, 0.025)

    add_tube(
        top_left,
        top_left + rear,
        0.025
    )

    add_tube(
        top_right,
        top_right + rear,
        0.025
    )

    add_tube(
        left + rear,
        top_left + rear,
        0.025
    )

    add_tube(
        right + rear,
        top_right + rear,
        0.025
    )

    add_tube(
        top_left + rear,
        top_right + rear,
        0.025
    )

    add_tube(
        left + rear,
        right + rear,
        0.025
    )

    # Rear net.
    for i in range(16):
        var x := lerpf(
            -half_width,
            half_width,
            float(i) / 15.0
        )

        var point := origin + rear + Vector3(x, 0, 0)

        add_net_line(
            point,
            point + Vector3.UP * GOAL_HEIGHT
        )

        add_net_line(
            point + Vector3.UP * GOAL_HEIGHT,
            point + Vector3.UP * GOAL_HEIGHT - rear
        )

    for i in range(11):
        var y := GOAL_HEIGHT * float(i) / 10.0

        add_net_line(
            left + rear + Vector3.UP * y,
            right + rear + Vector3.UP * y
        )

        for side in [left, right]:
            add_net_line(
                side + Vector3.UP * y,
                side + rear + Vector3.UP * y
            )

    # Side and upper net.
    for i in range(1, 6):
        var offset := rear * float(i) / 6.0

        for side in [left, right]:
            add_net_line(
                side + offset,
                side + offset + Vector3.UP * GOAL_HEIGHT
            )

        add_net_line(
            top_left + offset,
            top_right + offset
        )


func add_tube(
    start: Vector3,
    end: Vector3,
    radius: float,
    collision: bool = false
) -> void:
    var delta := end - start
    var length := delta.length()

    var y_axis := delta.normalized()
    var reference := Vector3.FORWARD

    if absf(y_axis.dot(reference)) > 0.95:
        reference = Vector3.RIGHT

    var x_axis := y_axis.cross(reference).normalized()
    var z_axis := x_axis.cross(y_axis).normalized()

    var rotation_basis := Basis(
        x_axis,
        y_axis,
        z_axis
    )

    var center := (start + end) * 0.5

    metal_transforms.append(
        Transform3D(
            rotation_basis.scaled_local(
                Vector3(radius * 2.0, length, radius * 2.0)
            ),
            center
        )
    )

    if collision:
        var body := StaticBody3D.new()
        city.add_child(body)

        body.transform = Transform3D(
            rotation_basis,
            center
        )

        var shape := CylinderShape3D.new()
        shape.radius = radius
        shape.height = length

        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)


func add_net_line(start: Vector3, end: Vector3) -> void:
    net_surface.add_vertex(start)
    net_surface.add_vertex(end)


func create_metal_batch() -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.5
    mesh.bottom_radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 8
    mesh.rings = 0

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#c3c1b5")
    material.metallic = 0.25
    material.roughness = 0.85

    mesh.material = material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = metal_transforms.size()

    for i in range(metal_transforms.size()):
        batch.set_instance_transform(
            i,
            metal_transforms[i]
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "FootballGoalBatch"
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    city.add_child(visual)


func create_net_mesh() -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#a6a69c")
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var visual := MeshInstance3D.new()
    visual.name = "FootballGoalNets"
    visual.mesh = net_surface.commit()
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    visual.visibility_range_end = 65.0

    city.add_child(visual)
