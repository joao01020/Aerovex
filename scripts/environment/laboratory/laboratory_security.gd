extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const Geometry = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const StaticMeshBatcher = preload(
    "res://scripts/environment/optimization/static_mesh_batcher.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

var visuals: Node3D
var collision_body: StaticBody3D

var metal: StandardMaterial3D
var glass: StandardMaterial3D
var white: StandardMaterial3D
var red: StandardMaterial3D


func _ready() -> void:
    metal = Geometry.material("#41484d")
    glass = Geometry.material("#527080")
    white = Geometry.material("#deded8")
    red = Geometry.material("#b93434")

    visuals = Node3D.new()
    visuals.name = "SecurityVisuals"
    add_child(visuals)

    collision_body = StaticBody3D.new()
    collision_body.name = "SecurityCollision"
    add_child(collision_body)

    create_guardhouse()
    create_barrier()

    var removed := StaticMeshBatcher.merge_children(visuals)

    print("[LaboratorySecurity] Batched meshes: ", removed)
    print("[LaboratorySecurity] Collision shapes: ",
        collision_body.get_child_count())


func create_box(
    center: Vector3,
    size: Vector3,
    material: Material,
    solid: bool = false
) -> void:
    Geometry.box(
        visuals,
        center,
        size,
        material,
        false
    )

    if not solid:
        return

    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    collision_body.add_child(collider)
    collider.position = center


func create_guardhouse() -> void:
    var base := Vector3(
        6.0,
        Layout.SURFACE_HEIGHT,
        10.5
    )

    # Main structure.
    create_box(
        base + Vector3(0, 1.4, 0),
        Vector3(3.0, 2.8, 3.0),
        CONCRETE,
        true
    )

    # Roof.
    create_box(
        base + Vector3(0, 2.9, 0),
        Vector3(3.4, 0.2, 3.4),
        metal,
        true
    )

    # Front window frame.
    create_box(
        base + Vector3(0, 1.85, 1.51),
        Vector3(2.4, 0.9, 0.04),
        metal
    )

    create_box(
        base + Vector3(0, 1.85, 1.54),
        Vector3(2.2, 0.72, 0.02),
        glass
    )

    # Side windows.
    for side in [-1.0, 1.0]:
        create_box(
            base + Vector3(side * 1.51, 1.85, 0),
            Vector3(0.04, 0.9, 2.4),
            metal
        )

        create_box(
            base + Vector3(side * 1.54, 1.85, 0),
            Vector3(0.02, 0.72, 2.2),
            glass
        )

    # Decorative rear door.
    create_box(
        base + Vector3(0, 1.05, -1.53),
        Vector3(0.95, 2.1, 0.06),
        metal
    )

    create_box(
        base + Vector3(0.3, 1.1, -1.58),
        Vector3(0.08, 0.05, 0.04),
        white
    )


func create_barrier() -> void:
    var base := Vector3(
        -3.8,
        Layout.SURFACE_HEIGHT,
        12.0
    )

    # Barrier housing.
    create_box(
        base + Vector3(0, 0.55, 0),
        Vector3(0.45, 1.1, 0.45),
        metal,
        true
    )

    # Lowered barrier arm.
    var arm_length := 7.0

    create_box(
        base + Vector3(arm_length * 0.5, 1.05, 0),
        Vector3(arm_length, 0.12, 0.10),
        white,
        true
    )

    # Red reflective markings.
    for i in range(10):
        create_box(
            base + Vector3(
                0.35 + float(i) * 0.7,
                1.05,
                0.055
            ),
            Vector3(0.35, 0.122, 0.012),
            red
        )

    print("[LaboratorySecurity] Barrier closed.")
