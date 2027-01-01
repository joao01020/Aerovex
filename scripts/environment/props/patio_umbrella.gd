extends RefCounted

static var canopy_mesh: ArrayMesh
static var pole_mesh: CylinderMesh
static var rib_mesh: CylinderMesh
static var fabric_material: StandardMaterial3D
static var metal_material: StandardMaterial3D

const RADIUS := 1.10
const EDGE_HEIGHT := 2.20
const TOP_HEIGHT := 2.45
const SIDES := 8


static func prepare_resources() -> void:
    if canopy_mesh != null:
        return

    fabric_material = StandardMaterial3D.new()
    fabric_material.albedo_color = Color("#202126")
    fabric_material.roughness = 1.0
    fabric_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    metal_material = StandardMaterial3D.new()
    metal_material.albedo_color = Color("#45484d")
    metal_material.roughness = 0.75

    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)

    for n in range(SIDES):
        var a := float(n) * TAU / SIDES
        var b := float(n + 1) * TAU / SIDES

        tool.add_vertex(Vector3(0, TOP_HEIGHT, 0))

        tool.add_vertex(Vector3(
            cos(a) * RADIUS,
            EDGE_HEIGHT,
            sin(a) * RADIUS
        ))

        tool.add_vertex(Vector3(
            cos(b) * RADIUS,
            EDGE_HEIGHT,
            sin(b) * RADIUS
        ))

    tool.generate_normals()

    canopy_mesh = tool.commit()
    canopy_mesh.surface_set_material(0, fabric_material)

    pole_mesh = CylinderMesh.new()
    pole_mesh.top_radius = 0.025
    pole_mesh.bottom_radius = 0.025
    pole_mesh.height = 1.38
    pole_mesh.radial_segments = 8
    pole_mesh.rings = 0
    pole_mesh.material = metal_material

    rib_mesh = CylinderMesh.new()
    rib_mesh.top_radius = 0.009
    rib_mesh.bottom_radius = 0.009
    rib_mesh.height = 1.0
    rib_mesh.radial_segments = 4
    rib_mesh.rings = 0
    rib_mesh.material = metal_material


static func create(
    parent: Node3D,
    origin: Vector3,
    angle: float = 0.0
) -> void:
    prepare_resources()

    var umbrella := Node3D.new()
    umbrella.name = "PatioUmbrella"
    umbrella.position = origin
    umbrella.rotation.y = angle
    parent.add_child(umbrella, true)

    var canopy := MeshInstance3D.new()
    canopy.mesh = canopy_mesh
    canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    umbrella.add_child(canopy)

    var pole := MeshInstance3D.new()
    pole.mesh = pole_mesh
    pole.position.y = 1.76
    pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    umbrella.add_child(pole)

    var ribs := MultiMesh.new()
    ribs.transform_format = MultiMesh.TRANSFORM_3D
    ribs.mesh = rib_mesh
    ribs.instance_count = SIDES

    for n in range(SIDES):
        var a := float(n) * TAU / SIDES

        var start := Vector3(0, TOP_HEIGHT - 0.02, 0)

        var end := Vector3(
            cos(a) * RADIUS,
            EDGE_HEIGHT - 0.02,
            sin(a) * RADIUS
        )

        var direction := end - start
        var axis_y := direction.normalized()
        var axis_x := Vector3.FORWARD.cross(axis_y).normalized()
        var axis_z := axis_x.cross(axis_y).normalized()

        var basis := Basis(
            axis_x,
            axis_y * direction.length(),
            axis_z
        )

        ribs.set_instance_transform(
            n,
            Transform3D(basis, (start + end) * 0.5)
        )

    var rib_visual := MultiMeshInstance3D.new()
    rib_visual.multimesh = ribs
    rib_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    umbrella.add_child(rib_visual)

    var body := StaticBody3D.new()
    umbrella.add_child(body)

    var pole_shape := CylinderShape3D.new()
    pole_shape.radius = 0.025
    pole_shape.height = 1.38

    var pole_collision := CollisionShape3D.new()
    pole_collision.shape = pole_shape
    pole_collision.position.y = 1.76
    body.add_child(pole_collision)

    var canopy_shape := canopy_mesh.create_trimesh_shape()

    var canopy_collision := CollisionShape3D.new()
    canopy_collision.shape = canopy_shape
    body.add_child(canopy_collision)
