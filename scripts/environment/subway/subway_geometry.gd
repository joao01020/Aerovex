extends RefCounted


static func box(
    parent: Node3D,
    center: Vector3,
    size: Vector3,
    material: Material,
    solid: bool = true
) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
    visual.position = center

    if solid:
        var body := StaticBody3D.new()
        visual.add_child(body)

        var shape := BoxShape3D.new()
        shape.size = size

        var collision := CollisionShape3D.new()
        collision.shape = shape
        body.add_child(collision)

    return visual


static func material(color: String, unshaded: bool = false) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = Color(color)
    result.roughness = 0.8

    if unshaded:
        result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    return result


static func text(
    parent: Node3D,
    value: String,
    center: Vector3,
    size: int,
    pixel_size: float,
    heading: float = 0.0
) -> void:
    var label := Label3D.new()
    label.text = value
    label.font_size = size
    label.pixel_size = pixel_size
    label.outline_size = 0
    label.shaded = false

    parent.add_child(label)
    label.position = center
    label.rotation.y = heading


static func stairs(
    parent: Node3D,
    start: Vector3,
    finish: Vector3,
    width: float,
    count: int,
    surface: Material
) -> void:
    var depth := (finish.z - start.z) / float(count)
    var rise := (start.y - finish.y) / float(count)

    for i in range(count):
        var top := start.y - rise * float(i + 1)

        box(
            parent,
            Vector3(
                start.x,
                top - rise / 2.0,
                start.z + depth * (float(i) + 0.5)
            ),
            Vector3(width, rise, depth),
            surface,
            false
        )

    var direction := finish - start

    var body := StaticBody3D.new()
    parent.add_child(body)

    body.rotation.x = atan2(-direction.y, direction.z)
    body.position = (start + finish) / 2.0 - body.basis.y * 0.1

    var shape := BoxShape3D.new()
    shape.size = Vector3(width, 0.2, direction.length())

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


static func light(
    parent: Node3D,
    center: Vector3,
    energy: float,
    distance: float
) -> void:
    var lamp := OmniLight3D.new()
    lamp.light_color = Color("#e3edff")
    lamp.light_energy = energy
    lamp.omni_range = distance
    lamp.shadow_enabled = false

    parent.add_child(lamp)
    lamp.position = center


static func sloped_solid(
    parent: Node3D,
    x_min: float,
    x_max: float,
    z_start: float,
    z_end: float,
    bottom_start: float,
    bottom_end: float,
    height: float,
    surface_material: Material,
    open_start: bool = false,
    open_end: bool = false
) -> void:
    var vertices := PackedVector3Array([
        Vector3(x_min, bottom_start, z_start),
        Vector3(x_max, bottom_start, z_start),
        Vector3(x_max, bottom_end, z_end),
        Vector3(x_min, bottom_end, z_end),
        Vector3(x_min, bottom_start + height, z_start),
        Vector3(x_max, bottom_start + height, z_start),
        Vector3(x_max, bottom_end + height, z_end),
        Vector3(x_min, bottom_end + height, z_end)
    ])

    var faces := [
        [0, 3, 2, 1],
        [4, 5, 6, 7],
        [0, 1, 5, 4],
        [3, 7, 6, 2],
        [0, 4, 7, 3],
        [1, 2, 6, 5]
    ]

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(surface_material)

    for face_index in range(faces.size()):
        if face_index == 2 and open_start:
            continue

        if face_index == 3 and open_end:
            continue

        var face: Array = faces[face_index]
        var origin: Vector3 = vertices[face[0]]
        var axis_u: Vector3 = (
            vertices[face[1]] - origin
        ).normalized()

        var normal: Vector3 = (
            (vertices[face[2]] - origin).cross(
                vertices[face[1]] - origin
            )
        ).normalized()

        var axis_v := normal.cross(axis_u).normalized()

        for index in [0, 1, 2, 0, 2, 3]:
            var point: Vector3 = vertices[face[index]]
            var offset := point - origin

            surface.set_normal(normal)
            surface.set_uv(Vector2(
                offset.dot(axis_u) / 2.0,
                offset.dot(axis_v) / 2.0
            ))

            surface.add_vertex(point)

    var visual := MeshInstance3D.new()
    visual.mesh = surface.commit()
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    var body := StaticBody3D.new()
    visual.add_child(body)

    var shape := ConvexPolygonShape3D.new()
    shape.points = vertices

    var collision := CollisionShape3D.new()
    collision.shape = shape

    body.add_child(collision)
