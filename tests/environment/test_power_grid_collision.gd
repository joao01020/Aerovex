extends SceneTree
const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")
const Drone = preload("res://scripts/flight/drone.gd")
const Damage = preload("res://scripts/systems/damage_system.gd")
class CityStub extends Node3D:
    var blocks: int = 5
    var block_size: float = 28.0
    var road_width: float = 8.0
class Visual extends Node3D:
    func update_damage(_integrity: float,_motors: Array) -> void:
        pass
class Effects extends Node3D:
    func register_crash(_intensity: float,_position: Vector3) -> void:
        pass
    func register_contact_audio(_intensity: float,_position: Vector3,_ground: bool) -> void:
        pass
    func update_motors(_motors: Array) -> void:
        pass
    func register_scrape_audio(_speed: float,_pos: Vector3) -> void:
        pass
    func stop_scrape_audio() -> void:
        pass
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var city := CityStub.new()
    root.add_child(city)
    current_scene = city
    Generator.new().generate(city,{})
    var grid = city.get_node("InteractivePowerGrid")
    var link: Dictionary = {}
    # Use a far-side main span that was not covered by the old three-post pilot.
    for entry in grid.link_records:
        if entry.a < 0 or entry.b < 0:
            continue
        if link.is_empty() or entry.pole_a.x > link.pole_a.x:
            link = entry
    if link.is_empty() or link.pole_a.x < 60.0:
        printerr("FAIL: no formerly static far-side span")
        quit(1)
        return
    var point: Vector3 = grid.cable_point(link.cables[1],0.5)
    var drone := Drone.new()
    var shape := CollisionShape3D.new()
    shape.name = "Collision"
    var box := BoxShape3D.new()
    box.size = Vector3(1.4,0.35,1.4)
    shape.shape = box
    drone.add_child(shape)
    var damage := Damage.new()
    damage.name = "DamageSystem"
    drone.add_child(damage)
    var visual := Visual.new()
    visual.name = "DroneVisual"
    drone.add_child(visual)
    var effects := Effects.new()
    effects.name = "CrashEffects"
    drone.add_child(effects)
    drone.position = point - Vector3.RIGHT*4.0
    drone.gravity_scale = 0.0
    city.add_child(drone)
    drone.linear_velocity = Vector3.RIGHT*26.0
    for i in range(120):
        await physics_frame
        if link.broken:
            break
    if not link.broken or grid.pole_records[link.a].fallen or grid.pole_records[link.b].fallen:
        for entry in grid.link_records:
            print("LINK ",entry.a," ",entry.b," broken ",entry.broken," body ",entry.body)
        printerr("FAIL: actual contact at 26 m/s failed to break the far-side wire with poles upright")
        print("Drone position ",drone.position," velocity ",drone.linear_velocity)
        quit(1)
        return
    print("PASS: actual drone contact at 26 m/s breaks a far-side wire without falling poles")
    if damage.impact_count <= 0:
        printerr("FAIL: existing damage path not called")
        quit(1)
        return
    print("PASS: existing damage path remains active, count=",damage.impact_count)
    await create_timer(1.25).timeout
    if not grid.pole_records[link.a].root.basis.is_equal_approx(Basis.IDENTITY) or not grid.pole_records[link.b].root.basis.is_equal_approx(Basis.IDENTITY):
        printerr("FAIL: a pole rotated")
        quit(1)
        return
    print("PASS: both poles remain upright")
    print("RESULT: 3 PASS, 0 FAIL")
    city.queue_free()
    await process_frame
    quit(0)
