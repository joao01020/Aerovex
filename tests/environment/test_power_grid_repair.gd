extends SceneTree

const Grid = preload("res://scripts/environment/infrastructure/power_grid_damage.gd")
const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")
const Outage = preload("res://scripts/environment/infrastructure/residential_power_outage.gd")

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

func make_ground(world: Node3D) -> void:
    var body := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(130, 1, 130)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)
    world.add_child(body)
    body.position.y = -0.5

func make_batch(parent: Node3D, batch_name: String, windows: Array[Transform3D], profiles: Array[Color]) -> MultiMeshInstance3D:
    var mesh := MultiMesh.new()
    mesh.transform_format = MultiMesh.TRANSFORM_3D
    mesh.use_colors = true
    mesh.mesh = QuadMesh.new()
    mesh.instance_count = windows.size()
    for i in range(windows.size()):
        mesh.set_instance_transform(i, windows[i])
        mesh.set_instance_color(i, profiles[i])
    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = mesh
    visual.set_meta("source_transforms", windows.duplicate())
    visual.set_meta("source_colors", profiles.duplicate())
    parent.add_child(visual)
    return visual

func alpha_at(batch: MultiMeshInstance3D, i: int) -> float:
    var colors: Array = batch.get_meta("source_colors")
    return colors[i].a

func has_ground_tail(record: Dictionary) -> bool:
    var visual = record.get("settled_wire")
    if not is_instance_valid(visual):
        return false
    for path in visual.get_meta("wire_paths", []):
        if path.size() < 2 or path[-1].y > 0.12:
            return false
    return true

func restored(record: Dictionary, rest_mesh: Mesh, rest_transform: Transform3D) -> bool:
    return not record.broken and record.visual.visible and record.visual.mesh == rest_mesh and not record.body.disabled and record.body.collision_layer == record.rest_layer and record.body.collision_mask == record.rest_mask and record.body.get_child(0).transform.is_equal_approx(rest_transform) and not record.has("settled_wire") and not record.has("loose_stubs")

func run() -> void:
    var city := Node3D.new()
    root.add_child(city)
    current_scene = city
    make_ground(city)
    var grid := Grid.new()
    city.add_child(grid)
    var generator := Generator.new()
    generator.city = city
    generator.grid_damage = grid
    generator.concrete = StandardMaterial3D.new()
    generator.metal = StandardMaterial3D.new()
    generator.cable_material = StandardMaterial3D.new()
    grid.cable_material = generator.cable_material
    var a := Vector3(0,0.2,0)
    var b := Vector3(12,0.2,0)
    var ha := Vector3(-5,0,3)
    var hb := Vector3(17,0,3)
    var hc := Vector3(22,0,-3)
    for base in [a,b]:
        generator.pilot_poles[base] = true
        generator.build_pole(base)
    generator.cable_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    generator.add_cable(a+Vector3(0,8.3,0),b+Vector3(0,8.3,0),0.3,0.018,a,b)
    generator.add_cable(a+Vector3(0,7.65,0),ha+Vector3(0,3.5,0),0.25,0.014,a,null,ha)
    generator.add_cable(b+Vector3(0,7.65,0),hb+Vector3(0,3.5,0),0.25,0.014,b,null,hb)
    generator.build_cable_batches()
    var windows: Array[Transform3D] = [
        Transform3D(Basis.IDENTITY,ha+Vector3(0,2,4)),
        Transform3D(Basis.IDENTITY,hb+Vector3(0,2,4)),
        Transform3D(Basis.IDENTITY,hc+Vector3(0,2,4))]
    var owners: Array[Vector3] = [ha,hb,hc]
    var colors: Array[Color] = [Color(1,1,1,17.0/255.0),Color(1,1,1,33.0/255.0),Color(1,1,1,49.0/255.0)]
    var glass := make_batch(city,"ResidentialWindowGlassBatch",windows,colors)
    var spill := make_batch(city,"ResidentialWindowSpillBatch",windows,colors)
    var manager := Outage.new()
    manager.recovery_seconds = 1.0
    manager.repair_retry_seconds = 0.2
    city.add_child(manager)
    manager.configure(city,grid,windows,owners,colors)
    var camera := Camera3D.new()
    camera.fov = 90.0
    city.add_child(camera)
    camera.position = Vector3(6,6,20)
    camera.look_at(Vector3(6,4,0))
    camera.make_current()
    await physics_frame
    await physics_frame

    var main: Dictionary = grid.link_records[0]
    var service: Dictionary = grid.link_records[2]
    var rest_mesh: Mesh = main.visual.mesh
    var rest_transform: Transform3D = main.body.get_child(0).transform
    var pole_a_pose: Transform3D = grid.pole_records[0].root.transform
    var pole_b_pose: Transform3D = grid.pole_records[1].root.transform
    var original_service_mesh: Mesh = service.visual.mesh
    var original_service_transform: Transform3D = service.body.get_child(0).transform
    check(manager.affected_house_count == 2 and manager.affected_window_count == 2, "Direct service records identify only actual connected homes")
    grid.receive_contact(false,0,18.0,Vector3(6,8,0),Vector3.RIGHT)
    check(main.broken and not manager.is_house_powered(hb) and manager.is_house_powered(ha) and manager.is_house_powered(hc),"Main break disconnects one residential feeder only")
    check(not grid.is_pole_energized(1) and grid.is_pole_energized(0),"Destination pole off; source pole remains active")
    check(is_zero_approx(alpha_at(glass,1)) and is_zero_approx(alpha_at(spill,1)) and is_equal_approx(alpha_at(glass,0),colors[0].a) and is_equal_approx(alpha_at(glass,2),colors[2].a),"Exact glass and spill profiles darken; unrelated homes unchanged")
    await process_frame
    await process_frame
    check(grid.cable_effects._spark_entries.has(a) and not grid.cable_effects._spark_entries.has(b),"Only energized pole sparks")
    check(has_ground_tail(main),"Both halves of a short pole span reach ground")
    check(not manager.can_repair_link(0),"Near active camera looking at cable blocks repair")
    camera.clear_current(false)
    check(not manager.can_repair_link(0),"Without a current camera repair waits safely")
    camera.make_current()
    manager.restore_power()
    check(main.broken and not manager.is_house_powered(hb),"Manual recovery entry point cannot bypass minimum delay")

    # Use a later independent fault to prove that a feeder repair cannot restore
    # a house while its service link is still broken.
    await create_timer(0.60).timeout
    manager.recovery_seconds = 2.0
    grid.receive_contact(false,2,16.0,Vector3(14,5,2),Vector3.RIGHT)
    await process_frame
    await process_frame
    check(service.broken and has_ground_tail(service),"Short residential broken wire rests on ground too")
    check(not grid.cable_effects._spark_entries.has(b),"Dead feeder does not spark on service break")
    await create_timer(0.52).timeout
    check(main.broken and service.broken and not manager.is_house_powered(hb),"Minimum time elapsed but visible damage remains disconnected")
    var bounds := grid.get_repair_bounds(0)
    camera.position = Vector3(bounds.get_center().x,bounds.get_center().y,bounds.end.z+34.9)
    camera.look_at(bounds.get_center())
    check(not manager.can_repair_link(0),"Visible repair blocked at 34.9 meters")
    camera.position.z = bounds.end.z+35.1
    camera.look_at(bounds.get_center())
    check(manager.can_repair_link(0),"Visible repair permitted at 35.1 meters")
    var drone_camera := Camera3D.new()
    city.add_child(drone_camera)
    drone_camera.global_position = Vector3(6,6,20)
    drone_camera.look_at(Vector3(6,4,0))
    drone_camera.make_current()
    check(not manager.can_repair_link(0),"Near active drone camera blocks even with player camera far away")
    drone_camera.look_at(drone_camera.global_position + Vector3.BACK)

    # Synchronize the effective camera transform before
    # evaluating visibility after an immediate rotation.
    drone_camera.force_update_transform()
    drone_camera.reset_physics_interpolation()

    await physics_frame
    await process_frame

    check(manager.can_repair_link(0),"Looking away permits near repair")
    var drone := Node3D.new()
    drone.name = "Drone"
    city.add_child(drone)
    drone.global_position = grid.to_global(grid.cable_point(main.cables[0],0.5))
    check(not manager.can_repair_link(0),"Repair cannot recreate a collider through the drone")
    drone.position = Vector3(100,100,100)
    await create_timer(0.30).timeout
    check(restored(main,rest_mesh,rest_transform),"Automatic repair restores original mesh and collision")
    check(not manager.is_house_powered(hb) and service.broken and is_zero_approx(alpha_at(glass,1)),"Overlapping service break keeps house dark after feeder repair")
    await create_timer(1.45).timeout
    check(restored(service,original_service_mesh,original_service_transform) and manager.is_house_powered(hb) and is_equal_approx(alpha_at(glass,1),colors[1].a) and is_equal_approx(alpha_at(spill,1),colors[1].a),"Last repaired link restores exact original lighting")
    check(grid.is_pole_energized(1) and grid.cable_effects._spark_entries.is_empty() and manager._timer.is_stopped(),"Feeder and timers recover; repaired sparks are removed")
    check(grid.pole_records[0].root.transform == pole_a_pose and grid.pole_records[1].root.transform == pole_b_pose,"Poles never move")

    manager.recovery_seconds = 1.0
    drone_camera.clear_current()
    camera.make_current()
    camera.position = Vector3(6,6,100)
    camera.look_at(Vector3(6,4,0))
    grid.receive_contact(false,2,20.0,Vector3(14,5,2),Vector3.RIGHT)
    await process_frame
    await process_frame
    check(service.broken and not manager.is_house_powered(hb) and manager.is_house_powered(ha),"Repaired service can break again")
    check(grid.cable_effects._spark_entries.has(b),"Restored active service pole sparks again")
    await create_timer(1.13).timeout
    check(restored(service,original_service_mesh,original_service_transform) and manager.is_house_powered(hb),"Far camera permits scheduled repair")
    check(not grid.is_processing() and not grid.is_physics_processing() and not manager.is_processing() and not manager.is_physics_processing() and manager._pending_links.is_empty(),"No new frame loop or work when all links are intact")
    city.queue_free()
    await process_frame
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
