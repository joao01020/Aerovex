extends SceneTree
const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")
const Layout = preload("res://scripts/environment/layout/organic_residential_layout.gd")
class CityStub extends Node3D:
    var blocks: int = 5
    var block_size: float = 28.0
    var road_width: float = 8.0
var passed := 0
var failed := 0
func _initialize() -> void:
    call_deferred("run")
func check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
        print("PASS: ",label)
    else:
        failed += 1
        printerr("FAIL: ",label)
func run() -> void:
    var city := CityStub.new()
    root.add_child(city)
    current_scene = city
    var gen = Generator.new()
    var connections: Dictionary = {}
    # Existing organic residential layout with approximate meter endpoints.
    for x in [36.0,72.0]:
        for z in [-36.0,0.0,36.0]:
            for dx in [-6.5,6.5]:
                for dz in [-6.5,6.5]:
                    var house := Vector3(x+dx,0,z+dz)
                    if Layout.can_place_house(house) and not house.is_equal_approx(Vector3(29.5,0,-6.5)):
                        connections[house] = house + Vector3(3.5,3.5,4)
    gen.generate(city, connections)
    var grid = city.get_node_or_null("InteractivePowerGrid")
    check(is_instance_valid(grid), "Interactive grid generated")
    if not is_instance_valid(grid):
        quit(1)
        return
    print("POLES: ",gen.poles, " INTERACTIVE: ",grid.pole_indices)
    print("LINKS: ",grid.link_records.size())
    check(grid.pole_records.size() == gen.poles.size() and grid.pole_records.size() > 3,"All existing connected poles are interactive")
    var total_cables := 0
    for entry in grid.link_records:
        total_cables += entry["cables"].size()
    check(total_cables == gen.main_cable_count + gen.service_cable_count and gen.static_cable_count == 0,"All main and service cables are interactive")
    var contacts_ok := true
    var total_shapes := 0
    for entry in grid.link_records:
        var body: StaticBody3D = entry["body"]
        total_shapes += body.get_child_count()
        if not body.is_in_group("interactive_power_grid") or not body.has_method("queue_drone_contact") or body.get_child_count() != entry["cables"].size()*4:
            contacts_ok = false
    check(contacts_ok and total_shapes == total_cables*4,"Every cable has four static contact capsules")
    print("[Test] Static cable capsules: ", total_shapes, " | Static poles: ", grid.pole_records.size())
    check(city.has_node("PowerGridCables"),"Map metadata preserved")
    check(city.get_node("PowerGridCables").get_meta("map_connections").size() == gen.main_cable_count + gen.service_cable_count,"All original map records retained")
    check(not grid.is_processing() and not grid.is_physics_processing(),"No grid processing loop")
    var main_id := -1
    var another := -1
    for i in range(grid.link_records.size()):
        var link = grid.link_records[i]
        if link.a >= 0 and link.b >= 0:
            if main_id == -1:
                main_id = i
            else:
                another = i
    check(main_id >= 0,"Connected main span")
    var span = grid.link_records[main_id]
    check(span.body.get_child_count() == span.cables.size()*4,"Simplified four capsules per cable")
    grid.receive_contact(false,main_id,4.0,Vector3.ZERO,Vector3.FORWARD)
    check(not span.broken and span.tween != null,"Low-speed sway")
    grid.receive_contact(false,main_id,12.0,Vector3.ZERO,Vector3.FORWARD)
    check(span.broken and span.body.collision_layer == 0 and not span.visual.visible,"Medium hit breaks and disables wire")
    check(not grid.pole_records[span.a].fallen and not grid.pole_records[span.b].fallen,"Medium hit preserves poles")
    check(another >= 0, "Second independent span exists")
    var heavy = grid.link_records[another]
    var a_body: StaticBody3D = grid.pole_records[heavy.a].body
    var a_layer := a_body.collision_layer
    var a_mask := a_body.collision_mask
    grid.receive_contact(false,another,25.0,Vector3.ZERO,Vector3.RIGHT)
    check(heavy.broken and not grid.pole_records[heavy.a].fallen and not grid.pole_records[heavy.b].fallen,"Strong wire strike breaks only the wire")
    grid.receive_contact(true,heavy.a,50.0,Vector3.ZERO,Vector3.RIGHT)
    await create_timer(1.3).timeout
    check(grid.pole_records[heavy.a].root.basis.is_equal_approx(Basis.IDENTITY) and grid.pole_records[heavy.b].root.basis.is_equal_approx(Basis.IDENTITY),"Both poles stay upright after strong impact")
    check(a_body.collision_layer == a_layer and a_body.collision_mask == a_mask,"Standing pole collider never disabled")
    var other_intact := false
    for id in grid.pole_records[heavy.a].links:
        if not grid.link_records[id].broken:
            other_intact = true
    for id in grid.pole_records[heavy.b].links:
        if not grid.link_records[id].broken:
            other_intact = true
    check(other_intact,"Adjacent spans stay intact")
    check(grid.spark_limit == 0,"Temporary sparks cleaned")
    city.queue_free()
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
