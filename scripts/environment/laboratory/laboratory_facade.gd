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
var dark: StandardMaterial3D
var indicator: StandardMaterial3D


func _ready() -> void:
    metal = Geometry.material("#89949e")
    metal.metallic = 0.6
    metal.roughness = 0.5

    dark = Geometry.material("#303840")
    indicator = Geometry.material("#d5a940", true)

    visuals = Node3D.new()
    visuals.name = "FacadeVisuals"
    add_child(visuals)

    collision_body = StaticBody3D.new()
    collision_body.name = "FacadeCollision"
    add_child(collision_body)

    create_entrance_cover()
    create_elevator()

    var removed := StaticMeshBatcher.merge_children(visuals)

    print("[LaboratoryFacade] Batched meshes: ", removed)
    print("[LaboratoryFacade] Collision shapes: ",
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


func create_entrance_cover() -> void:
    var opening := Layout.entrance_rect()
    var center := opening.get_center()

    var x := center.x - Layout.POSITION.x
    var z := center.y - Layout.POSITION.z
    var ground := Layout.SURFACE_HEIGHT

    # Side walls.
    for side in [-1.0, 1.0]:
        create_box(
            Vector3(x + side * 2.05, ground + 1.7, z),
            Vector3(0.3, 3.4, opening.size.y),
            CONCRETE,
            true
        )

    # Roof.
    create_box(
        Vector3(x, ground + 3.5, z),
        Vector3(4.7, 0.3, opening.size.y + 0.6),
        CONCRETE,
        true
    )

    # Rear closure.
    var rear_z := opening.end.y - Layout.POSITION.z

    create_box(
        Vector3(x, ground + 1.7, rear_z - 0.15),
        Vector3(3.8, 3.4, 0.3),
        CONCRETE,
        true
    )

    # Front header.
    var front_z := opening.position.y - Layout.POSITION.z

    create_box(
        Vector3(x, ground + 3.0, front_z),
        Vector3(3.8, 0.6, 0.25),
        CONCRETE,
        true
    )

    create_box(
        Vector3(x, ground + 3.0, front_z - 0.14),
        Vector3(3.3, 0.38, 0.03),
        dark
    )

    Geometry.text(
        visuals,
        "ACESSO RESTRITO",
        Vector3(x, ground + 3.0, front_z - 0.17),
        64,
        0.003,
        PI
    )


func create_elevator() -> void:
    var base := Vector3(
        2.0,
        Layout.SURFACE_HEIGHT,
        -6.0
    )

    # Decorative elevator shaft.
    create_box(
        base + Vector3(0, 1.7, 0),
        Vector3(2.8, 3.4, 3.0),
        CONCRETE,
        true
    )

    # Door frame.
    create_box(
        base + Vector3(0, 1.25, -1.53),
        Vector3(2.3, 2.5, 0.08),
        dark
    )

    # Metallic door panels.
    for side in [-1.0, 1.0]:
        create_box(
            base + Vector3(side * 0.51, 1.15, -1.59),
            Vector3(1.0, 2.25, 0.04),
            metal
        )

    # Access panel.
    create_box(
        base + Vector3(1.28, 1.3, -1.54),
        Vector3(0.16, 0.30, 0.06),
        dark
    )

    create_box(
        base + Vector3(1.28, 1.37, -1.58),
        Vector3(0.07, 0.07, 0.02),
        indicator
    )

    Geometry.text(
        visuals,
        "ELEVADOR",
        base + Vector3(0, 2.85, -1.53),
        48,
        0.003,
        PI
    )
