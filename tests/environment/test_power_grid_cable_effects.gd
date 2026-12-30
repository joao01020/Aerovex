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

func make_ground(world: Node3D) -> void:
    var body := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(100.0, 1.0, 100.0)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)
    world.add_child(body)
    body.position.y = -0.5

func add_span(generator: RefCounted, a: Vector3, b: Vector3) -> void:
    for offset in [-0.42, 0.0, 0.42]:
        generator.add_cable(a+Vector3(offset,8.3,0), b+Vector3(offset,8.3,0), 0.35, 0.018, a, b)

func ground_path_length(paths: Array, radius: float) -> float:
    var result := 0.0
    for path in paths:
        for i in range(1, path.size()):
            if path[i].y <= radius + 0.10 and path[i-1].y <= radius + 0.10:
                result += path[i].distance_to(path[i-1])
    return result

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    current_scene = world
    make_ground(world)
    var grid := Grid.new()
    world.add_child(grid)
    var generator := Generator.new()
    generator.city = world
    generator.grid_damage = grid
    generator.concrete = StandardMaterial3D.new()
    generator.metal = StandardMaterial3D.new()
    generator.cable_material = StandardMaterial3D.new()
    grid.cable_material = generator.cable_material
    var a := Vector3(0,0.2,0)
    var b := Vector3(24,0.2,0)
    var c := Vector3(48,0.2,0)
    generator.pilot_poles[a] = true
    generator.pilot_poles[b] = true
    generator.build_pole(a)
    generator.build_pole(b)
    generator.build_pole(c)
    generator.cable_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    add_span(generator,a,b)
    add_span(generator,b,c)
    generator.build_cable_batches()
    await physics_frame
    await physics_frame

    var link: Dictionary = grid.link_records[0]
    var original_mesh: Mesh = link["visual"].mesh
    var center_before: Vector3 = link["body"].get_child(1).position
    var cable: Dictionary = link["cables"][0]
    grid.receive_contact(false,0,3.0,Vector3(9,8,0),Vector3.DOWN)
    await create_timer(0.24).timeout
    var low_level: int = link["sag_level"]
    check(low_level > 0 and not link["broken"], "Slow strike bends cable without breaking")
    check(link["body"].get_child(1).position.y < center_before.y - 0.25, "Collision capsule follows sag")
    check(grid.cable_effects.sag_point(cable,0.0,low_level) == cable["start"] and grid.cable_effects.sag_point(cable,1.0,low_level) == cable["end"], "Both cable ends stay attached")
    check(link["visual"].position == Vector3.ZERO and link["visual"].mesh != original_mesh, "Mesh actually deforms instead of moving the whole span")
    await create_timer(0.65).timeout
    check(link["sag_level"] == 0 and link["visual"].mesh == original_mesh and link["body"].get_child(1).position.is_equal_approx(center_before), "Mesh and colliders recover to rest shape")
    grid.receive_contact(false,0,9.0,Vector3(9,8,0),Vector3.DOWN)
    await create_timer(0.24).timeout
    check(int(link["sag_level"]) > low_level, "Heavier non-breaking strike makes a deeper belly")
    check(link["sag_meshes"].size() <= 11,"Sag stages are bounded and cached")

    grid.receive_contact(false,0,12.0,Vector3(9,8,0),Vector3.DOWN)
    await process_frame
    await process_frame
    check(link["broken"] and not link["visual"].visible and link["body"].collision_layer == 0, "Breaking disables the old suspended cable")
    check(is_instance_valid(link.get("settled_wire")) and link["settled_wire"].visible, "Broken halves remain visible")
    check(grid.cable_effects._spark_entries.has(a) and grid.cable_effects._spark_entries.has(b), "Standing endpoints show small sparks")
    check(grid.cable_effects._spark_entries[a]["emitter"].amount == 6, "Small six-particle burst, no light")

    var paths: Array = link["settled_wire"].get_meta("wire_paths")
    var ground_length := ground_path_length(paths,0.0225)
    print("[Test] Ground cable length: ", ground_length)
    check(ground_length > 2.0, "Long broken wires reach the ground from standing poles")
    check(paths[0][0].is_equal_approx(grid.cable_effects.endpoint_in_grid(grid,link,cable,0)), "Loose wire remains attached to the original pole")
    check(link["body"].collision_layer == 0,"Broken ground wire is visual-only")
    grid.receive_contact(true,0,50.0,a,Vector3.BACK)
    grid.receive_contact(true,1,50.0,b,Vector3.BACK)
    check(not grid.pole_records[0]["fallen"] and not grid.pole_records[1]["fallen"],"Direct impacts never topple a pole")
    check(not grid.link_records[1]["broken"],"Direct pole impact does not break nearby cables")
    check(link["settled_wire"].visible and grid.cable_effects._spark_entries.has(a) and grid.cable_effects._spark_entries.has(b),"Original loose wires and standing sparks preserved")
    grid.receive_contact(false,1,25.0,Vector3(36,8,0),Vector3.BACK)
    await process_frame
    await process_frame
    check(grid.link_records[1]["broken"] and grid.link_records[1]["settled_wire"].visible,"Strong hit breaks neighboring span")
    check(grid.cable_effects._spark_entries.has(c),"Static neighboring standing pole sparks too")
    await create_timer(7.0).timeout
    check(grid.cable_effects._spark_entries.is_empty() and grid.cable_effects._spark_timer.is_stopped(),"Temporary residual sparks expire and timer stops")
    check(not grid.is_processing() and not grid.is_physics_processing(),"No grid frame loop added")

    world.queue_free()
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
