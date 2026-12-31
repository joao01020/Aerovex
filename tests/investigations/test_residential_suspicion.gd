extends SceneTree
const Risk = preload("res://scripts/investigations/residential_suspicion.gd")
const Case = preload("res://scripts/investigations/residential_case.gd")
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const Service = preload("res://scripts/investigations/residential_investigation.gd")
const Net = preload("res://scripts/network/network_registry.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const Explorer = preload("res://scripts/ui/residential_device_explorer.gd")

class Network extends Node:
    var registry = Net.new()
    var initialized := true
    func get_registry(): return registry

class Drone extends Node3D:
    func is_stored() -> bool: return false
    func get_aircraft_status() -> String: return "FLYING"

class Inventory extends Node:
    func has_equipment(id: String) -> bool: return id == "board-001"

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> bool:
    if not ok:
        push_error("FAIL: " + label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func run() -> void:
    var risk := Risk.new("residence_a")
    risk.update(0)
    risk.update(10000)
    if not check(risk.score == 0, "idle scan adds no suspicion"): return
    if not check(risk.begin(10000), "begin session"): return
    risk.update(45000)
    if not check(risk.score == 35 and risk.snapshot(45000)["level"] == "moderada", "moderate at 35 sec"): return
    risk.begin(45000)
    risk.update(80000)
    if not check(risk.score == 70 and risk.session_seconds == 70 and risk.snapshot(80000)["level"] == "alta", "high at 70 sec and no reset"): return
    risk.end(80000)
    risk.update(90000)
    if not check(is_equal_approx(risk.score, 66.5), "idle decay"): return
    risk.begin(90000)
    if not check(risk.update(124000) and risk.detections == 1 and risk.active and risk.alerting, "alert before cutoff"): return
    if not check(not risk.update(125000) and risk.alerting and risk.active, "alert is one shot"): return
    risk.end(126000)
    if not check(risk.alerting and not risk.begin(127000), "early disconnect cannot cancel alert"): return
    risk.update(128000)
    if not check(not risk.alerting and risk.snapshot(128000)["blocked"] and not risk.begin(129000), "cooldown starts after reaction"): return
    risk.update(173000)
    if not check(is_equal_approx(risk.score, 45) and risk.begin(173000), "cooldown expires but retains suspicion"): return
    var future := Risk.new("residence_future")
    if not check(future.score == 0 and future.profile["rate"] > risk.profile["rate"], "separate configurable residence"): return

    Markers._loaded = true
    Markers._nogueira_phase = "continued"
    Markers._started = {"residence_a": true}
    Markers._finished = {}
    var world := Node3D.new()
    root.add_child(world)
    var network := Network.new()
    world.add_child(network)
    if not check(Case.install(network.registry), "residence registered"): return
    var router = network.registry.get_device(Case.ROUTER_ID)
    var drone := Drone.new()
    world.add_child(drone)
    drone.position = router.world_position
    var player := Node3D.new()
    world.add_child(player)
    player.position = router.world_position
    var inventory := Inventory.new()
    world.add_child(inventory)
    var job := Service.new()
    job.configure(drone, network, Storage.new(), player, inventory)
    world.add_child(job)
    job.get_conditions("drone")
    if not check(job.suspicion_timer.is_stopped() and job.suspicion.score == 0, "service idle"): return
    if not check(job.connect_network("drone") and not job.suspicion_timer.is_stopped(), "drone connects"): return
    # Seed score deterministically, without sleeping or modifying real saves.
    job.suspicion.score = 40
    job.suspicion.session_seconds = 40
    if not check(job.connect_network("drone") and job.suspicion.session_seconds >= 40, "same connection does not reset time"): return
    job.disconnect_explorer("drone")
    if not check(job.suspicion_timer.is_stopped() and job.connect_network("esp32") and job.suspicion.score >= 39, "switching tools retains risk"): return
    if not check(not job.can_explore_device(Case.MARINA_PHONE_ID, "esp32"), "Marina remains protected"): return
    var explorer := Explorer.new()
    root.add_child(explorer)
    explorer.configure(job, job.get_devices("esp32")[0], "esp32")
    explorer._open_folder("Mensagens")
    explorer._open_file("phone_clara")
    if not check(not explorer.opened_file.is_empty() and explorer.suspicion_meter.value >= 39, "preview shows shared suspicion"): return
    await create_timer(0.3).timeout
    job.suspicion.score = 99.9
    job.suspicion.last_ms = Time.get_ticks_msec() - 200
    if not check(job.read_explorer_file(Case.PHONE_ID, "esp32", "phone_clara")["success"] and job.suspicion.alerting, "alert leaves short reaction window"): return
    if not check(job.intrusion_alert_count == 1 and is_instance_valid(job.intrusion_audio) and job.intrusion_audio.stream.get_length() > 0.5, "one original spatial notification"): return
    if not check(not job.connect_network("drone") and job.has_network_session("esp32"), "cannot switch tools during alert"): return
    if not check(job.intrusion_alert_count == 1, "repeated queries do not replay notification"): return
    # Advance only the deadline, without sleeping four seconds in headless tests.
    job.suspicion.alert_until_ms = Time.get_ticks_msec() - 1
    await create_timer(0.02).timeout
    if not check(not job.read_explorer_file(Case.PHONE_ID, "esp32", "phone_clara")["success"], "cutoff blocks reads"): return
    explorer._tick()
    if not check(explorer.opened_file.is_empty() and explorer.copy_button.disabled, "detection closes preview"): return
    if not check(not job.connect_network("drone") and not job.connect_network("esp32"), "both tools blocked"): return
    if not check(job.suspicion_timer.is_stopped(), "timer stops on detection"): return
    if not check(job.copy_explorer_files(Case.PHONE_ID, "esp32", ["phone_clara"])["copied"].is_empty(), "blocked copy rejected"): return
    explorer.free()
    await create_timer(0.8).timeout
    job.intrusion_audio.stop()
    world.free()
    await process_frame
    print("RESIDENTIAL_SUSPICION_OK")
    quit()
# Residential intrusion alert V1
