extends SceneTree

const Outage = preload("res://scripts/environment/infrastructure/residential_power_outage.gd")
const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")
const SpatialBatcher = preload("res://scripts/world/streaming/spatial_batcher.gd")
const Config = preload("res://scripts/world/streaming/chunk_config.gd")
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
        print("PASS: ", label)
    else:
        failed += 1
        printerr("FAIL: ", label)

func make_batch(parent: Node3D, batch_name: String, windows: Array[Transform3D], profiles: Array[Color]) -> MultiMeshInstance3D:
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    batch.mesh = QuadMesh.new()
    batch.instance_count = windows.size()
    for i in range(windows.size()):
        batch.set_instance_transform(i, windows[i])
        batch.set_instance_color(i, profiles[i])
    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.set_meta("source_transforms", windows.duplicate())
    visual.set_meta("source_colors", profiles.duplicate())
    parent.add_child(visual)
    return visual

func all_profiles_match(city: Node3D, expected: Dictionary, off_houses: Array) -> bool:
    var nodes := city.get_children()
    var hlod := city.get_node_or_null("RegionalHLOD")
    if hlod != null:
        nodes.append_array(hlod.get_children())
    var count := 0
    for node in nodes:
        if not node is MultiMeshInstance3D:
            continue
        if not (String(node.name).begins_with("ResidentialWindowGlassBatch") or String(node.name).begins_with("ResidentialWindowSpillBatch")):
            continue
        var transforms: Array = node.get_meta("source_transforms", [])
        var colors: Array = node.get_meta("source_colors", [])
        for i in range(transforms.size()):
            var t: Transform3D = transforms[i]
            var p := city.to_local(node.to_global(t.origin)).snapped(Vector3(0.01,0.01,0.01))
            var record: Array = expected[p]
            var color: Color = record[0]
            if record[1] in off_houses:
                color.a = 0.0
            if not colors[i].is_equal_approx(color):
                return false
            # Headless dummy renderer cannot read back per-instance colors; the
            # metadata tracks the exact same values passed to set_instance_color.
            if DisplayServer.get_name() != "headless" and not node.multimesh.get_instance_color(i).is_equal_approx(color):
                return false
            count += 1
    return count > 0

func run() -> void:
    var city := CityStub.new()
    root.add_child(city)
    city.position = Vector3(30, 1, -20)
    current_scene = city
    var camera := Camera3D.new()
    camera.position = Vector3(1000, 70, 1000)
    city.add_child(camera)
    camera.make_current()
    # Two houses share a feeder; a third has a different feeder.
    var a := Vector3(29.5,0,6.5)
    var b := Vector3(42.5,0,6.5)
    var c := Vector3(65.5,0,29.5)
    var unconnected := Vector3(78.5,0,29.5)
    var connections: Dictionary = {
        a: Vector3(29.5,3.5,8),
        b: Vector3(42.5,3.5,8),
        c: Vector3(65.5,3.5,31)}
    var generator := Generator.new()
    generator.generate(city, connections)
    var grid = city.get_node_or_null("InteractivePowerGrid")
    if grid == null:
        check(false, "Entire network generated")
        quit(1)
        return
    var feeders: Dictionary = grid.get_meta("residential_feeders", {})
    check(feeders.size() == 3 and feeders[a] == feeders[b] and feeders[a] != feeders[c], "Real feeder mapping distinguishes houses")
    var ids: Dictionary = {}
    for i in range(grid.link_records.size()):
        var record: Dictionary = grid.link_records[i]
        if record["house"] != null:
            ids[record["house"]] = i
    check(ids.size() == 3 and ids.has(a) and ids.has(b) and ids.has(c), "Each service span retains its actual house identifier")
    var pole_ab := int(grid.pole_indices[feeders[a]])
    var pole_c := int(grid.pole_indices[feeders[c]])
    var feeder_ids := [pole_ab,pole_c]
    var main_feeding := -1
    var main_no_houses := -1
    for i in range(grid.link_records.size()):
        var record: Dictionary = grid.link_records[i]
        if record["house"] != null or record["a"] < 0 or record["b"] < 0:
            continue
        if record["a"] in feeder_ids or record["b"] in feeder_ids:
            main_feeding = i
        else:
            main_no_houses = i
    check(main_feeding >= 0 and main_no_houses >= 0, "Generated spans with and without residential feeders")
    if main_feeding < 0 or main_no_houses < 0:
        quit(1)
        return

    var windows: Array[Transform3D] = [
        Transform3D(Basis.IDENTITY, a+Vector3(0,2,4)),
        Transform3D(Basis.IDENTITY, a+Vector3(1,2,-4)),
        Transform3D(Basis.IDENTITY, b+Vector3(0,2,4)),
        Transform3D(Basis.IDENTITY, c+Vector3(0,2,4)),
        Transform3D(Basis.IDENTITY, c+Vector3(1,2,-4)),
        Transform3D(Basis.IDENTITY, unconnected+Vector3(0,2,4))]
    var owners: Array[Vector3] = [a,a,b,c,c,unconnected]
    var profiles: Array[Color] = [Color(1,1,1,1.0/255.0),Color(1,1,1,17.0/255.0),Color(1,1,1,42.0/255.0),Color(1,1,1,19.0/255.0),Color(1,1,1,0),Color(1,1,1,33.0/255.0)]
    var expected: Dictionary = {}
    for i in range(windows.size()):
        expected[windows[i].origin.snapped(Vector3(0.01,0.01,0.01))] = [profiles[i],owners[i]]
    var config := Config.new()
    var batcher := SpatialBatcher.new()
    batcher.create_world_batches(city, "ResidentialWindowGlassBatch", QuadMesh.new(), windows, profiles, config)
    make_batch(city,"ResidentialWindowSpillBatch",windows,profiles)
    var frames := make_batch(city,"ResidentialWindowFrameBatch",windows,profiles)
    var manager := Outage.new()
    manager.recovery_seconds = 1.0
    city.add_child(manager)
    manager.configure(city,grid,windows,owners,profiles)
    check(manager.affected_house_count == 3 and manager.affected_window_count == 5, "All and only connected homes registered")
    check(not manager.is_processing() and not manager.is_physics_processing(), "No frame processing")
    check(all_profiles_match(city,expected,[]), "Normal profiles retained")
    await physics_frame
    await physics_frame

    grid.receive_contact(false,int(ids[a]),4.0,Vector3.ZERO,Vector3.RIGHT)
    check(not manager.outage_active and grid.link_records[int(ids[a])]["tween"] != null,"Light service contact stretches wire without outage")
    grid.receive_contact(false,main_feeding,12.0,Vector3.ZERO,Vector3.RIGHT)
    var main_off: Array = manager._link_houses.get(main_feeding, [])
    check(grid.link_records[main_feeding]["broken"] and not main_off.is_empty() and manager.outage_active and all_profiles_match(city,expected,main_off), "Feeding span cuts only houses of its disconnected feeder")
    grid.receive_contact(false,main_no_houses,25.0,Vector3.ZERO,Vector3.RIGHT)
    var nonfeeding_span: Dictionary = grid.link_records[main_no_houses]
    check(nonfeeding_span["broken"] and not grid.pole_records[nonfeeding_span["a"]]["fallen"] and not grid.pole_records[nonfeeding_span["b"]]["fallen"] and not manager._link_houses.has(main_no_houses),"Non-residential break leaves poles upright and adds no blackout")
    check(all_profiles_match(city,expected,main_off),"No collateral darkening")
    # Wait for both physical repairs before the independent service-link checks.
    await create_timer(1.20).timeout

    grid.receive_contact(false,int(ids[a]),12.0,Vector3.ZERO,Vector3.RIGHT)
    check(not manager.is_house_powered(a) and manager.is_house_powered(b) and manager.is_house_powered(c), "Only severed service house loses power; shared pole neighbor stays lit")
    check(all_profiles_match(city,expected,[a]), "Glass and spill off for house A only")
    check(frames.get_meta("source_colors") == profiles,"Frames remain unchanged")
    var container := Node3D.new()
    container.name = "RegionalHLOD"
    city.add_child(container)
    var proxy_windows: Array[Transform3D] = [windows[0],windows[2],windows[3]]
    var proxy_profiles: Array[Color] = [Color(1,1,1,0),profiles[2],profiles[3]]
    make_batch(container,"ResidentialWindowGlassBatch_HLOD1",proxy_windows,proxy_profiles)
    check(all_profiles_match(city,expected,[a]),"Late visual inherits individual outage")
    await create_timer(0.60).timeout
    grid.receive_contact(true,pole_c,25.0,Vector3.ZERO,Vector3.RIGHT)
    check(manager.is_house_powered(c),"Direct pole hit never causes an outage")
    grid.receive_contact(false,int(ids[c]),25.0,Vector3.ZERO,Vector3.RIGHT)
    check(not manager.is_house_powered(a) and not manager.is_house_powered(c) and manager.is_house_powered(b),"Strong service-wire break affects only its house")
    check(all_profiles_match(city,expected,[a,c]),"Two independent outages")
    await create_timer(0.50).timeout
    check(manager.is_house_powered(a) and not manager.is_house_powered(c) and manager.outage_active,"First house restores on its own deadline")
    check(all_profiles_match(city,expected,[c]),"Second outage unaffected by first restoration")
    await create_timer(0.60).timeout
    check(not manager.outage_active and manager.get_node("PowerRecoveryTimer").is_stopped(),"One timer restores remaining house and stops")
    check(all_profiles_match(city,expected,[]),"Original profiles restored exactly")

    grid.receive_contact(true,pole_ab,50.0,Vector3.ZERO,Vector3.RIGHT)
    check(not manager.outage_active and manager.is_house_powered(b),"Shared pole remains powered after a direct hit")
    # The remaining service on the shared pole is broken by sustained pulling.
    var b_link_id := int(ids[b])
    var b_link: Dictionary = grid.link_records[b_link_id]
    var b_point: Vector3 = grid.to_global(grid.cable_point(b_link.cables[0],0.5))
    for i in range(25):
        grid.receive_cable_pull(b_link_id,1.0,b_point,Vector3.RIGHT,1.0,0.08,i==0)
        if b_link.broken:
            break
    check(b_link.broken and manager.is_house_powered(a) and not manager.is_house_powered(b) and manager.is_house_powered(c),"Progressive pull breaks the exact service and only that home loses power")
    check(all_profiles_match(city,expected,[b]),"Only pulled service house dark")
    await create_timer(0.6).timeout
    grid.receive_contact(true,pole_c,50.0,Vector3.ZERO,Vector3.RIGHT)
    await create_timer(0.5).timeout
    check(not manager.outage_active and manager.is_house_powered(unconnected),"Unrelated pole impacts do not restart residential timers")
    check(all_profiles_match(city,expected,[]),"All profiles and non-connected homes preserved")
    check(not grid.pole_records[pole_ab]["fallen"] and not grid.pole_records[pole_c]["fallen"],"Power recovery leaves all poles upright")
    await create_timer(0.8).timeout
    city.queue_free()
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
