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

const STEPS = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const STAIR_COUNT := 30
const STAIR_WIDTH := 3.6


func _ready() -> void:
    var opening := Layout.entrance_rect()
    var center := opening.get_center()

    var start := Vector3(
        center.x - Layout.POSITION.x,
        Layout.SURFACE_HEIGHT,
        opening.position.y - Layout.POSITION.z
    )

    var finish := Vector3(
        start.x,
        Layout.UNDERGROUND_HEIGHT,
        opening.end.y - Layout.POSITION.z
    )

    create_stairs(start, finish)

    create_side_walls(start, finish)
    create_handrails(start, finish)

    var removed := StaticMeshBatcher.merge_children(self)

    print("[LaboratoryEntrance] Steps: ", STAIR_COUNT - 1)
    print("[LaboratoryEntrance] Batched meshes: ", removed)


func create_side_walls(
    start: Vector3,
    finish: Vector3
) -> void:
    var length := finish.z - start.z
    var center_z := (start.z + finish.z) * 0.5

    var bottom := Layout.UNDERGROUND_HEIGHT - 0.4
    var top := Layout.SURFACE_HEIGHT + 1.1

    for side in [-1.0, 1.0]:
        Geometry.box(
            self,
            Vector3(
                start.x + side * 1.9,
                (top + bottom) * 0.5,
                center_z
            ),
            Vector3(0.2, top - bottom, length),
            CONCRETE
        )


func create_stairs(
    start: Vector3,
    finish: Vector3
) -> void:
    var depth := (
        (finish.z - start.z) / float(STAIR_COUNT)
    )

    var rise := (
        (start.y - finish.y) / float(STAIR_COUNT)
    )

    # The underground floor replaces the final tread.
    for i in range(STAIR_COUNT - 1):
        var top := start.y - rise * float(i + 1)
        var height := top - Layout.UNDERGROUND_HEIGHT

        Geometry.box(
            self,
            Vector3(
                start.x,
                Layout.UNDERGROUND_HEIGHT + height * 0.5,
                start.z + depth * (float(i) + 0.5)
            ),
            Vector3(STAIR_WIDTH, height, depth),
            STEPS,
            false
        )

    # Preserve a single smooth collision ramp.
    var direction := finish - start

    var body := StaticBody3D.new()
    body.name = "StairCollision"
    add_child(body)

    body.rotation.x = atan2(
        -direction.y,
        direction.z
    )

    body.position = (
        (start + finish) * 0.5
        - body.basis.y * 0.1
    )

    var shape := BoxShape3D.new()
    shape.size = Vector3(
        STAIR_WIDTH,
        0.2,
        direction.length()
    )

    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


func create_handrails(
    start: Vector3,
    finish: Vector3
) -> void:
    var metal := Geometry.material("#89949e")
    metal.metallic = 0.6
    metal.roughness = 0.4

    var direction := finish - start

    for side in [-1.0, 1.0]:
        var center := (start + finish) * 0.5
        center.x += side * 1.7
        center.y += 0.9

        var rail := Geometry.box(
            self,
            center,
            Vector3(0.06, 0.06, direction.length()),
            metal,
            false
        )

        rail.rotation.x = atan2(
            -direction.y,
            direction.z
        )
