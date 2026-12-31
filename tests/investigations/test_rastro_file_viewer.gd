extends SceneTree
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
    for source in ["drone", "esp32"]:
        if not check(not job.read_explorer_file(Case.PHONE_ID, source, "phone_clara")["success"], "session required"): return
        if not check(job.connect_network(source), "connected " + source): return
        if not check(not job.read_explorer_file(Case.MARINA_PHONE_ID, source, "phone_clara")["success"], "protected preview blocked"): return
        if not check(not job.read_explorer_file(Case.PHONE_ID, source, "pc_agenda")["success"], "wrong device rejected"): return
        var devices := job.get_devices(source)
        var explorer := Explorer.new()
        root.add_child(explorer)
        explorer.configure(job, devices[0], source)
        if not check(not explorer.records[0].has("content") and int(explorer.records[0]["size_bytes"]) > 0, "listing exposes size but not body"): return
        explorer._open_folder("Mensagens")
        explorer._toggle(true, "phone_work")
        var start: int = explorer.started_ms
        explorer._open_file("phone_clara")
        if not check(explorer.opened_file == "phone_clara" and not explorer.opened_text.is_empty(), "preview opened"): return
        var preview := explorer.contents.find_child("RemoteFilePreview", true, false) as TextEdit
        if not check(is_instance_valid(preview) and not preview.editable and preview.text == explorer.opened_text, "read-only viewer"): return
        var storage = job._storage_for(source)
        if not check(not storage.has_file("residence_a_phone_clara.txt"), "preview is not copy"): return
        if not check(explorer.started_ms == start and not explorer.clock.is_stopped(), "same running timer"): return
        explorer._copy()
        if not check(storage.has_file("residence_a_phone_clara.txt") and not storage.has_file("residence_a_phone_work.txt"), "copy only opened file"): return
        if not check(explorer.selected.has("phone_work") and explorer.copy_button.disabled, "selection retained and copied button disabled"): return
        explorer._close_file()
        if not check(explorer.folder == "Mensagens" and not explorer.copy_button.disabled, "return to folder and selection"): return
        explorer._open_file("phone_clara")
        job.disconnect_explorer(source)
        explorer._tick()
        if not check(explorer.opened_file.is_empty() and explorer.opened_text.is_empty() and explorer.copy_button.disabled, "disconnect clears preview and disables copy"): return
        explorer.free()
    world.free()
    print("RASTRO_VIEWER_OK")
    quit()
