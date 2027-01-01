extends RefCounted

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const GROUND = preload(
    "res://assets/materials/environment/park_ground.tres"
)

const SIZE := 28.0
const WIDTH := 1.8
const HEIGHT := 0.2


func generate(city: Node3D, origin: Vector3) -> void:
    var root := Node3D.new()
    root.name = "UrbanIndependentPlot"
    city.add_child(root)
    root.position = origin

    var inner_size := SIZE - WIDTH * 2.0

    create_surface(
        root,
        "UrbanPlotGround",
        Vector3(0, HEIGHT * 0.5, 0),
        Vector3(inner_size, HEIGHT, inner_size),
        GROUND
    )

    var edge := (SIZE - WIDTH) * 0.5

    for side in [-1.0, 1.0]:
        create_surface(
            root,
            "UrbanPlotSidewalk",
            Vector3(0, HEIGHT * 0.5, side * edge),
            Vector3(SIZE, HEIGHT, WIDTH),
            CONCRETE
        )

        create_surface(
            root,
            "UrbanPlotSidewalk",
            Vector3(side * edge, HEIGHT * 0.5, 0),
            Vector3(WIDTH, HEIGHT, inner_size),
            CONCRETE
        )

    print("[UrbanPlot] Independent plot: ", origin)


func create_surface(
    parent: Node3D,
    surface_name: String,
    center: Vector3,
    dimensions: Vector3,
    material: Material
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual, true)
    visual.position = center

    var body := StaticBody3D.new()
    visual.add_child(body)

    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)
