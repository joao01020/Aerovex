extends SceneTree

const Grid = preload("res://scripts/environment/infrastructure/power_grid_damage.gd")
const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")

var passed := 0
var failed := 0

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
        print("PASS: ", label)
    else:
        failed += 1
        printerr("FAIL: ", label)

func make_box(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
    var body := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)
    parent.add_child(body)
    body.position = center
    return body

func make_roof(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    parent.add_child(visual)
    visual.position = center
    visual.create_trimesh_collision()
    return visual.get_child(0) as StaticBody3D


func head_overlaps(pole: Node3D, body: StaticBody3D, obstacle: StaticBody3D) -> bool:
    var query := PhysicsShapeQueryParameters3D.new()
    query.collision_mask = 1
    query.exclude = [body.get_rid()]
    for child in pole.get_children():
        if not child is MeshInstance3D or child == body.get_parent():
            continue
        var box := BoxShape3D.new()
        var bounds: AABB = child.get_aabb()
        box.size = bounds.size
        query.shape = box
        query.transform = child.global_transform * Transform3D(Basis.IDENTITY,bounds.get_center())
        for hit in pole.get_world_3d().direct_space_state.intersect_shape(query,32):
            if hit.get("collider") == obstacle:
                return true
    return false


func angle_of(pole: Node3D) -> float:
    return rad_to_deg(pole.basis.y.angle_to(Vector3.UP))

func overlaps(body: StaticBody3D, obstacle: StaticBody3D) -> bool:
    for child in body.get_children():
        if not child is CollisionShape3D:
            continue
        var query := PhysicsShapeQueryParameters3D.new()
        query.shape = child.shape
        query.transform = child.global_transform
        query.collision_mask = 1
        query.exclude = [body.get_rid()]
        var hits := body.get_world_3d().direct_space_state.intersect_shape(query,32)
        for hit in hits:
            if hit.get("collider") == obstacle:
                return true
    return false

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    current_scene = world
    var grid := Grid.new()
    grid.cable_material = StandardMaterial3D.new()
    world.add_child(grid)
    var generator := Generator.new()
    generator.city = world
    generator.grid_damage = grid
    generator.concrete = StandardMaterial3D.new()
    generator.metal = StandardMaterial3D.new()
    var bases: Array[Vector3] = []
    for z in [0.0, 25.0, 50.0, 75.0, 100.0]:
        var base := Vector3(0, 0.2, z)
        bases.append(base)
        generator.pilot_poles[base] = true
        generator.build_pole(base)

    var ground := make_box(world, Vector3(0,-0.5,50), Vector3(40,1,130))
    var wall := make_box(world, bases[1] + Vector3(3.2,2.0,0), Vector3(0.4,4,8))
    var thin := make_box(world, bases[2] + Vector3(6.2,3.0,0), Vector3(0.02,6,8))
    var roof := make_roof(world, bases[3] + Vector3(4.6,6.2,0), Vector3(3,0.2,5))
    # Fall along +Z: only the crossarm reaches this offset lateral obstacle.
    var head_obstacle := make_box(world, bases[4] + Vector3(0.52,5.5,5), Vector3(0.12,4,0.30))
    await physics_frame
    await physics_frame
    var axes: Array[Vector3] = [Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT,Vector3.BACK]
    var blockers: Array[StaticBody3D] = [ground,wall,thin,roof,head_obstacle]

    check(not grid.has_method("fall_pole"), "Pole fall routine removed")
    var original_transforms: Array[Transform3D] = []
    for record in grid.pole_records:
        original_transforms.append(record.root.transform)
    for i in range(bases.size()):
        grid.receive_contact(true,i,50.0,bases[i],axes[i])
    var clear_frames := true
    var clear_head_frames := true
    for frame in range(85):
        await physics_frame
        for i in range(bases.size()):
            if overlaps(grid.pole_records[i].body,blockers[i]):
                clear_frames = false
            if i > 0 and head_overlaps(grid.pole_records[i].root,grid.pole_records[i].body,blockers[i]):
                clear_head_frames = false
    check(clear_frames,"Pole shaft never enters buildings")
    check(clear_head_frames,"Pole head never enters roofs or walls")
    var unchanged := true
    var colliders_active := true
    for i in range(grid.pole_records.size()):
        var record: Dictionary = grid.pole_records[i]
        if record.fallen or not record.root.transform.is_equal_approx(original_transforms[i]):
            unchanged = false
        if record.body.collision_layer == 0 or record.body.collision_mask == 0:
            colliders_active = false
    check(unchanged,"All poles retain their original transforms")
    check(colliders_active,"All pole colliders remain active")
    check(not grid.is_processing() and not grid.is_physics_processing(),"No additional frame loop")
    world.queue_free()
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
