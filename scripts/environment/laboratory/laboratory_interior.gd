extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const Servers = preload(
    "res://scripts/environment/laboratory/laboratory_servers.gd"
)

const Research = preload(
    "res://scripts/environment/laboratory/laboratory_research.gd"
)

const ControlRoom = preload(
    "res://scripts/environment/laboratory/laboratory_control.gd"
)

const Signage = preload(
    "res://scripts/environment/laboratory/laboratory_signage.gd"
)

const Power = preload(
    "res://scripts/environment/laboratory/laboratory_power.gd"
)

const Lighting = preload(
    "res://scripts/environment/laboratory/laboratory_lighting.gd"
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

const WALL_THICKNESS := 0.25
const CEILING_THICKNESS := 0.3
const CEILING_HEIGHT := -0.5

var visuals: Node3D
var collision_body: StaticBody3D


func _ready() -> void:
    visuals = Node3D.new()
    visuals.name = "InteriorVisuals"
    add_child(visuals)

    collision_body = StaticBody3D.new()
    collision_body.name = "InteriorCollision"
    add_child(collision_body)

    create_perimeter()
    create_ceiling()
    create_partitions()

    var servers := Servers.new()
    servers.name = "LaboratoryServers"
    add_child(servers)

    var research := Research.new()
    research.name = "LaboratoryResearch"
    add_child(research)

    var control_room := ControlRoom.new()
    control_room.name = "LaboratoryControl"
    add_child(control_room)

    var signage := Signage.new()
    signage.name = "LaboratorySignage"
    add_child(signage)

    var power := Power.new()
    power.name = "LaboratoryPower"
    add_child(power)

    var lighting := Lighting.new()
    lighting.name = "LaboratoryLighting"
    add_child(lighting)

    power.power_changed.connect(lighting.set_power)
    lighting.set_power(power.is_powered())

    var removed := StaticMeshBatcher.merge_children(visuals)

    print("[LaboratoryInterior] Batched meshes: ", removed)
    print("[LaboratoryInterior] Collision shapes: ",
        collision_body.get_child_count())


func create_solid(
    center: Vector3,
    size: Vector3
) -> void:
    Geometry.box(
        visuals,
        center,
        size,
        CONCRETE,
        false
    )

    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    collision_body.add_child(collider)
    collider.position = center


func create_perimeter() -> void:
    var half := Layout.INTERIOR_SIZE * 0.5

    var height := (
        CEILING_HEIGHT - Layout.UNDERGROUND_HEIGHT
    )

    var center_y := (
        Layout.UNDERGROUND_HEIGHT + height * 0.5
    )

    for side in [-1.0, 1.0]:
        create_solid(
            Vector3(
                side * (half.x - WALL_THICKNESS * 0.5),
                center_y,
                0.0
            ),
            Vector3(
                WALL_THICKNESS,
                height,
                Layout.INTERIOR_SIZE.y
            )
        )

        create_solid(
            Vector3(
                0.0,
                center_y,
                side * (half.y - WALL_THICKNESS * 0.5)
            ),
            Vector3(
                Layout.INTERIOR_SIZE.x - WALL_THICKNESS * 2.0,
                height,
                WALL_THICKNESS
            )
        )


func create_ceiling() -> void:
    var origin := Vector2(
        Layout.POSITION.x,
        Layout.POSITION.z
    )

    var area := Rect2(
        origin - Layout.INTERIOR_SIZE * 0.5,
        Layout.INTERIOR_SIZE
    )

    for section in Layout.subtract_entrance(area):
        var center := section.get_center() - origin

        create_solid(
            Vector3(
                center.x,
                CEILING_HEIGHT + CEILING_THICKNESS * 0.5,
                center.y
            ),
            Vector3(
                section.size.x,
                CEILING_THICKNESS,
                section.size.y
            )
        )


func create_partitions() -> void:
    # Server room.
    create_partition(
        Vector2(-2.5, -11.75),
        Vector2(-2.5, -8.2)
    )

    create_partition(
        Vector2(-6.2, -11.75),
        Vector2(-6.2, 0.0)
    )

    create_partition(
        Vector2(-11.75, 0.0),
        Vector2(-10.5, 0.0)
    )

    create_partition(
        Vector2(-7.5, 0.0),
        Vector2(-6.2, 0.0)
    )

    # Research laboratory.
    create_partition(
        Vector2(3.5, -11.75),
        Vector2(3.5, 0.0)
    )

    create_partition(
        Vector2(3.5, 0.0),
        Vector2(6.0, 0.0)
    )

    create_partition(
        Vector2(9.0, 0.0),
        Vector2(11.75, 0.0)
    )

    # Control room.
    create_partition(
        Vector2(-11.75, 7.0),
        Vector2(-1.5, 7.0)
    )

    create_partition(
        Vector2(1.5, 7.0),
        Vector2(11.75, 7.0)
    )

    print("[LaboratoryInterior] Partitions created.")


func create_partition(
    start: Vector2,
    finish: Vector2
) -> void:
    var height := (
        CEILING_HEIGHT - Layout.UNDERGROUND_HEIGHT
    )

    var center := (start + finish) * 0.5
    var length := start.distance_to(finish)

    var along_x := absf(finish.x - start.x) > 0.01

    var size := Vector3(
        length if along_x else WALL_THICKNESS,
        height,
        WALL_THICKNESS if along_x else length
    )

    create_solid(
        Vector3(
            center.x,
            Layout.UNDERGROUND_HEIGHT + height * 0.5,
            center.y
        ),
        size
    )
