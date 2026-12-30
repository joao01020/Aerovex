extends RefCounted


const SubwayLayout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)

const PARKING_WIDTH := 11.0
const PARKING_DEPTH := 5.5
const SPACE_WIDTH := 2.5
const SPACE_COUNT := 4
const LINE_WIDTH := 0.10

const PLAZA_MATERIAL = preload(
    "res://assets/materials/environment/plaza_worn.tres"
)

const PLAZA_OPTIMIZED_MATERIAL = preload(
    "res://assets/materials/environment/plaza_optimized.tres"
)


func generate(
    city: Node3D,
    origin: Vector3,
    plaza_size: float
) -> void:
    var root := Node3D.new()
    root.name = "CentralPlaza"
    city.add_child(root)
    root.position = origin

    var half := plaza_size / 2.0
    var main_depth := plaza_size - PARKING_DEPTH
    var side_width := (plaza_size - PARKING_WIDTH) / 2.0

    var main_area := Rect2(
        Vector2(origin.x - half, origin.z - half),
        Vector2(plaza_size, main_depth)
    )

    var sections := SubwayLayout.subtract_entrance(main_area)

    for i in range(sections.size()):
        var section := sections[i]
        var center := section.get_center()

        create_segment(
            root,
            "MainPlaza%d" % i,
            Vector3(center.x - origin.x, 0.1, center.y - origin.z),
            Vector3(section.size.x, 0.2, section.size.y)
        )

    for side in [-1.0, 1.0]:
        create_segment(
            root,
            "SidePlaza",
            Vector3(
                side * (PARKING_WIDTH / 2.0 + side_width / 2.0),
                0.1,
                half - PARKING_DEPTH / 2.0
            ),
            Vector3(side_width, 0.2, PARKING_DEPTH)
        )

    var parking := Node3D.new()
    parking.name = "PublicParking"
    root.add_child(parking)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#d2d0c5")
    material.roughness = 0.95

    var back := half - PARKING_DEPTH + 0.25
    var front := half - 0.25
    var line_length := front - back
    var total_width := SPACE_COUNT * SPACE_WIDTH

    for i in range(SPACE_COUNT + 1):
        var x := -total_width / 2.0 + i * SPACE_WIDTH

        create_marking(
            parking,
            material,
            Vector3(x, 0.012, (back + front) / 2.0),
            Vector2(LINE_WIDTH, line_length)
        )

    create_marking(
        parking,
        material,
        Vector3(0.0, 0.012, back - LINE_WIDTH / 2.0),
        Vector2(total_width + LINE_WIDTH, LINE_WIDTH)
    )

    print("[Parking] Central plaza spaces: ", SPACE_COUNT)


func create_segment(
    parent: Node3D,
    segment_name: String,
    position_value: Vector3,
    size_value: Vector3
) -> void:
    var body := StaticBody3D.new()
    body.name = segment_name
    parent.add_child(body)
    body.position = position_value

    var mesh := BoxMesh.new()
    mesh.size = size_value
    mesh.material = (
        PLAZA_OPTIMIZED_MATERIAL
        if "--enable-plaza-optimization" in OS.get_cmdline_user_args()
        else PLAZA_MATERIAL
    )

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(visual)

    var shape := BoxShape3D.new()
    shape.size = size_value

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


func create_marking(
    parent: Node3D,
    material: Material,
    position_value: Vector3,
    size_value: Vector2
) -> void:
    var mesh := PlaneMesh.new()
    mesh.size = size_value
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = position_value
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
