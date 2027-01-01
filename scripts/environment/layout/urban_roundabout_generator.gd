extends RefCounted

const Layout = preload(
    "res://scripts/environment/layout/urban_road_layout.gd"
)

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt_weathered.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const SEGMENTS := 64


func generate(city: Node3D) -> void:
    if city.has_node("UrbanRoundabout"):
        return

    var root := Node3D.new()
    root.name = "UrbanRoundabout"
    city.add_child(root)

    var center := Layout.ROUNDABOUT_CENTER
    var outer := Layout.ROUNDABOUT_OUTER_RADIUS
    var inner := Layout.ROUNDABOUT_INNER_RADIUS

    root.position = Vector3(center.x, 0.0, center.y)

    var road_material := ASPHALT.duplicate() as ShaderMaterial

    road_material.set_shader_parameter(
        "base_uv_scale",
        Vector2(1.5926, 1.0)
    )

    create_ring(
        root, "UrbanRoundaboutRoad",
        inner, outer, 0.025, road_material
    )

    create_solid_disk(
        root, "UrbanRoundaboutCurb",
        inner, 0.20, CONCRETE, true
    )

    var grass := StandardMaterial3D.new()
    grass.albedo_color = Color("#526747")
    grass.roughness = 1.0

    create_solid_disk(
        root, "UrbanRoundaboutIsland",
        inner - 0.25, 0.21, grass, false
    )

    print("[UrbanRoundabout] Center: ", center)
    print("[UrbanRoundabout] Diameter: ", outer * 2.0)


func create_ring(
    parent: Node3D,
    surface_name: String,
    inner: float,
    outer: float,
    height: float,
    material: Material
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(SEGMENTS):
        var a := TAU * float(i) / float(SEGMENTS)
        var b := TAU * float(i + 1) / float(SEGMENTS)

        var p0 := ring_point(a, inner, height)
        var p1 := ring_point(a, outer, height)
        var p2 := ring_point(b, outer, height)
        var p3 := ring_point(b, inner, height)

        add_triangle(surface, p0, p1, p2)

        if inner > 0.0:
            add_triangle(surface, p0, p2, p3)

    surface.generate_normals()
    surface.generate_tangents()

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)


func ring_point(
    angle: float,
    radius: float,
    height: float
) -> Vector3:
    return Vector3(
        cos(angle) * radius,
        height,
        sin(angle) * radius
    )


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    for point in [a, b, c]:
        surface.set_uv(Vector2(point.x, point.z) / 2.0)
        surface.add_vertex(point)


func create_solid_disk(
    parent: Node3D,
    surface_name: String,
    radius: float,
    height: float,
    material: Material,
    collision: bool
) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 64
    mesh.rings = 0

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = mesh
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)
    visual.position.y = height * 0.5

    if collision:
        var body := StaticBody3D.new()
        body.name = "IslandCollision"
        visual.add_child(body)

        var shape := CylinderShape3D.new()
        shape.radius = radius
        shape.height = height

        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)
