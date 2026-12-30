extends RefCounted

const ASPHALT = preload(
    "res://assets/materials/environment/asphalt_weathered.tres"
)

const SIDE_X: float = 10.3
const SIDE_EDGE: float = 12.86

const FRONT_LEFT: float = -5.5
const FRONT_RIGHT: float = 5.7
const FRONT_BACK: float = 7.85
const FRONT_EDGE: float = 12.85

const PAVEMENT_Y: float = 0.2
const ROAD_Y: float = 0.005
const SURFACE_Y: float = 0.206
const LINE_Y: float = 0.219


func get_pavement_sections(size: float) -> Array[Rect2]:
    var h := size * 0.5

    var sections: Array[Rect2] = [
        Rect2(-h, -h, size, h - 5.06),
        Rect2(-h, -5.06, h + SIDE_EDGE, 10.12),
        Rect2(-h, 5.06, size, FRONT_EDGE - 5.06),
        Rect2(-h, FRONT_EDGE, h + FRONT_LEFT, h - FRONT_EDGE),
        Rect2(FRONT_RIGHT, FRONT_EDGE, h - FRONT_RIGHT, h - FRONT_EDGE)
    ]

    return sections


func generate(city: Node3D, origin: Vector3, size: float) -> void:
    var root := Node3D.new()
    root.name = "CommercialParking"

    city.add_child(root)
    root.position = origin

    create_surface(root, size)
    create_markings(root)

    print("[CommercialParking] Spaces: 7")
    print("[CommercialParking] Recessed accesses: 2")
    print("[CommercialParking] Static visual batches: 2")


func append_plane(
    tool: SurfaceTool,
    dimensions: Vector2,
    center: Vector3,
    basis: Basis = Basis.IDENTITY
) -> void:
    var plane := PlaneMesh.new()
    plane.size = dimensions

    tool.append_from(
        plane,
        0,
        Transform3D(basis, center)
    )


func create_surface(root: Node3D, size: float) -> void:
    var h := size * 0.5

    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)

    append_plane(
        tool,
        Vector2(5.12, 10.12),
        Vector3(SIDE_X, SURFACE_Y, 0)
    )

    append_plane(
        tool,
        Vector2(FRONT_RIGHT - FRONT_LEFT, 5.0),
        Vector3(
            (FRONT_LEFT + FRONT_RIGHT) * 0.5,
            SURFACE_Y,
            (FRONT_BACK + FRONT_EDGE) * 0.5
        )
    )

    var rise := PAVEMENT_Y - ROAD_Y
    var side_run := h - SIDE_EDGE
    var front_run := h - FRONT_EDGE

    var middle_y := (PAVEMENT_Y + ROAD_Y) * 0.5 + 0.006

    append_plane(
        tool,
        Vector2(
            sqrt(side_run * side_run + rise * rise),
            10.12
        ),
        Vector3(
            (SIDE_EDGE + h) * 0.5,
            middle_y,
            0.0
        ),
        Basis(Vector3.BACK, -atan2(rise, side_run))
    )

    append_plane(
        tool,
        Vector2(
            FRONT_RIGHT - FRONT_LEFT,
            sqrt(front_run * front_run + rise * rise)
        ),
        Vector3(
            (FRONT_LEFT + FRONT_RIGHT) * 0.5,
            middle_y,
            (FRONT_EDGE + h) * 0.5
        ),
        Basis(Vector3.RIGHT, atan2(rise, front_run))
    )

    var visual := MeshInstance3D.new()
    visual.name = "ParkingAsphalt"
    visual.mesh = tool.commit()
    visual.material_override = ASPHALT
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    root.add_child(visual)

    var body := StaticBody3D.new()
    body.name = "ParkingAccessCollision"
    root.add_child(body)

    var side_points: Array[Vector3] = [
        Vector3(SIDE_EDGE, PAVEMENT_Y, -5.06),
        Vector3(SIDE_EDGE, PAVEMENT_Y, 5.06),
        Vector3(h, ROAD_Y, -5.06),
        Vector3(h, ROAD_Y, 5.06)
    ]

    var front_points: Array[Vector3] = [
        Vector3(FRONT_LEFT, PAVEMENT_Y, FRONT_EDGE),
        Vector3(FRONT_RIGHT, PAVEMENT_Y, FRONT_EDGE),
        Vector3(FRONT_LEFT, ROAD_Y, h),
        Vector3(FRONT_RIGHT, ROAD_Y, h)
    ]

    create_ramp_collision(body, side_points)
    create_ramp_collision(body, front_points)


func create_ramp_collision(
    body: StaticBody3D,
    top: Array[Vector3]
) -> void:
    var points := PackedVector3Array()

    for point in top:
        points.append(point)
        points.append(Vector3(point.x, -0.05, point.z))

    var shape := ConvexPolygonShape3D.new()
    shape.points = points

    var collision := CollisionShape3D.new()
    collision.shape = shape

    body.add_child(collision)


func add_line(
    transforms: Array[Transform3D],
    x: float,
    z: float,
    width: float,
    depth: float
) -> void:
    transforms.append(
        Transform3D(
            Basis.from_scale(Vector3(width, 0.008, depth)),
            Vector3(x, LINE_Y, z)
        )
    )


func create_markings(root: Node3D) -> void:
    var transforms: Array[Transform3D] = []

    for i in range(5):
        add_line(
            transforms,
            SIDE_X,
            -5.0 + float(i) * 2.5,
            5.0,
            0.10
        )

    add_line(transforms, 7.8, 0.0, 0.10, 10.0)

    for i in range(4):
        add_line(
            transforms,
            FRONT_LEFT + float(i) * 2.5,
            (FRONT_BACK + FRONT_EDGE) * 0.5,
            0.10,
            5.0
        )

    add_line(
        transforms,
        FRONT_LEFT + 3.75,
        FRONT_BACK,
        7.5,
        0.10
    )

    # Entrance direction marking.
    add_line(transforms, 3.85, 11.0, 0.15, 2.0)

    for side in [-1.0, 1.0]:
        transforms.append(
            Transform3D(
                Basis(Vector3.UP, float(side) * 0.70)
                * Basis.from_scale(Vector3(0.15, 0.008, 0.9)),
                Vector3(3.85 + float(side) * 0.28, LINE_Y, 10.2)
            )
        )

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#d9d9d2")
    material.roughness = 1.0

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = transforms.size()

    for i in range(transforms.size()):
        multimesh.set_instance_transform(i, transforms[i])

    var batch := MultiMeshInstance3D.new()
    batch.name = "CommercialParkingMarkingsBatch"
    batch.multimesh = multimesh
    batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    root.add_child(batch)
