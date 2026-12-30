extends SceneTree

const Generator = preload("res://scripts/environment/infrastructure/power_grid_generator.gd")
const Drone = preload("res://scripts/flight/drone.gd")
const Damage = preload("res://scripts/systems/damage_system.gd")

class CityStub extends Node3D:
    var blocks: int = 5
    var block_size: float = 28.0
    var road_width: float = 8.0

class Controller extends Node:
    var connected: bool = true
    var roll: float = 0.0
    var pitch: float = 0.0
    var throttle: float = 0.0
    var yaw: float = 0.0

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

func make_drone(city: Node3D, point: Vector3, controller: Controller) -> RigidBody3D:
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
    drone.position = point
    city.add_child(drone)

    # Isolate physics from motor audio.
    var motor_audio := drone.get_node_or_null("DroneMotorAudio")
    if is_instance_valid(motor_audio):
        motor_audio.free()
    drone.hardware_controller = controller
    drone.aircraft_state.transition_to(drone.AircraftState.State.ARMED)
    drone.aircraft_state.transition_to(drone.AircraftState.State.FLYING)
    drone.can_sleep = false
    return drone

func run() -> void:
    var city := CityStub.new()
    root.add_child(city)
    current_scene = city
    var gen := Generator.new()
    gen.generate(city,{})
    var grid = city.get_node("InteractivePowerGrid")
    var link_id := -1
    var physical_id := -1
    for i in range(grid.link_records.size()):
        var entry: Dictionary = grid.link_records[i]
        if entry.a >= 0 and entry.b >= 0:
            if link_id < 0:
                link_id = i
            elif entry.pole_a.x > 60.0:
                physical_id = i
                break
    check(link_id >= 0 and physical_id >= 0,"Two existing cable spans selected")
    if link_id < 0 or physical_id < 0:
        quit(1)
        return

    var link: Dictionary = grid.link_records[link_id]
    var cable: Dictionary = link.cables[1]
    var point: Vector3 = grid.cable_point(cable,0.5)
    var original_mesh: Mesh = link.visual.mesh
    var original_shape: Transform3D = link.body.get_child(5).transform
    var original_point: Vector3 = grid.cable_effects.sag_point(cable,0.5,0)
    grid.receive_cable_pull(link_id,2.0,point,Vector3.RIGHT,0.3,0.08,true)
    var first: float = link.pull_tension
    check(first > 0.0 and link.pull_active and not link.broken,"Slow contact begins a pull but does not break")
    var bent_point: Vector3 = grid.cable_effects.pull_point(cable,0.5,link,link.pull_level)
    check(bent_point.x > original_point.x and is_equal_approx(bent_point.y,original_point.y),"Stretch follows horizontal pull instead of always sagging")
    check(grid.cable_effects.pull_point(cable,0.0,link,link.pull_level) == cable.start and grid.cable_effects.pull_point(cable,1.0,link,link.pull_level) == cable.end,"Both attachment points stay fixed")
    check(not link.body.get_child(5).transform.is_equal_approx(original_shape),"Existing contact capsules follow deformation")
    for i in range(5):
        grid.receive_cable_pull(link_id,0.0,point,Vector3.RIGHT,0.35,0.08,false)
    check(link.pull_tension > first and not link.broken,"Sustained low-speed effort accumulates tension")
    grid.end_cable_pull(link_id)
    await create_timer(0.6).timeout
    check(not link.pull_active and is_zero_approx(link.pull_tension) and link.visual.mesh == original_mesh,"Release returns the original cable mesh")
    check(link.body.get_child(5).transform.is_equal_approx(original_shape),"Release restores collision geometry")
    for i in range(25):
        grid.receive_cable_pull(link_id,1.0,point,Vector3.RIGHT,1.0,0.08,i==0)
        if link.broken:
            break
    check(link.broken and not grid.pole_records[link.a].fallen and not grid.pole_records[link.b].fallen,"Persistent pull breaks only the wire even at low speed")
    await process_frame
    await process_frame
    check(is_instance_valid(link.get("settled_wire")) and link.settled_wire.visible,"Broken wire remains visible")
    check(not grid.is_processing() and not grid.is_physics_processing(),"Grid has no new frame loop")

    # Actual rigid-body/flight integration with a hardware joystick mock.
    var physical: Dictionary = grid.link_records[physical_id]
    var middle: Vector3 = grid.cable_point(physical.cables[1],0.5)
    var controller := Controller.new()
    city.add_child(controller)
    var drone := make_drone(city,middle-Vector3.RIGHT*1.4,controller)
    controller.roll = 0.65
    var saw_pull := false
    for frame in range(180):
        await physics_frame
        if physical.get("pull_active",false):
            saw_pull = true
            break
        if physical.broken:
            break
    check(saw_pull and not physical.broken,"Real drone with joystick begins a slow pull")
    controller.roll = -0.65
    for frame in range(70):
        await physics_frame
        if not physical.get("pull_active",false) and is_zero_approx(float(physical.get("pull_tension",0.0))):
            break
    check(not physical.broken and not physical.get("pull_active",false) and is_zero_approx(float(physical.get("pull_tension",0.0))),"Real joystick reversal releases the cable")
    drone.queue_free()
    await process_frame

    var next_drone := make_drone(city,middle-Vector3.RIGHT*1.4,controller)
    controller.roll = 0.65
    var peak_tension := 0.0
    for frame in range(330):
        await physics_frame
        peak_tension = maxf(peak_tension,float(physical.get("pull_tension",0.0)))
        if physical.broken:
            break
    print("[Test] Real pull peak tension: ",peak_tension," position: ",next_drone.position)
    check(physical.broken and peak_tension > 0.3,"Actual sustained flight builds tension before breaking the cable")
    check(not grid.pole_records[physical.a].fallen and not grid.pole_records[physical.b].fallen,"Actual pull never moves the poles")
    city.queue_free()
    await process_frame
    print("RESULT: ",passed," PASS, ",failed," FAIL")
    quit(0 if failed == 0 else 1)
