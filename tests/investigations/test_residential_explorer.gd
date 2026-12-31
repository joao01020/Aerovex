extends SceneTree
const Case = preload("res://scripts/investigations/residential_case.gd")
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const Service = preload("res://scripts/investigations/residential_investigation.gd")
const Net = preload("res://scripts/network/network_registry.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const Explorer = preload("res://scripts/ui/residential_device_explorer.gd")
const Terminal = preload("res://scripts/ui/hacking_terminal_hud.gd")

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

func check(ok: bool, message: String) -> bool:
    if not ok:
        push_error("FAIL: " + message)
        quit(1)
        return false
    print("PASS: ", message)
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
    var store := Storage.new()
    var job := Service.new()
    job.configure(drone, network, store, player, inventory)
    world.add_child(job)
    if not check(job.explorer_files(Case.PHONE_ID, "drone").is_empty(), "session required"): return
    for source in ["drone", "esp32"]:
        if not check(job.connect_network(source), "connect " + source): return
        if not check(job.explorer_files(Case.MARINA_PHONE_ID, source).is_empty(), "protected device"): return
        if not check(job.copy_explorer_files(Case.MARINA_PHONE_ID, source, ["phone_clara"])["copied"].is_empty(), "protected copy blocked"): return
        var devices := job.get_devices(source)
        var explorer := Explorer.new()
        root.add_child(explorer)
        explorer.configure(job, devices[0], source)
        if not check(explorer.contents.get_child(0).get_child_count() == 4, "four folder tiles"): return
        if not check(explorer.copy_button.disabled, "zero selected disables copy"): return
        explorer._open_folder("Mensagens")
        explorer._toggle(true, "phone_clara")
        explorer._open_folder("Downloads")
        if not check(explorer.selected.size() == 1 and not explorer.copy_button.disabled, "selection across folders"): return
        explorer._copy()
        var storage = job._storage_for(source)
        if not check(storage.has_file("residence_a_phone_clara.txt") and not storage.has_file("residence_a_phone_archive.txt"), "only selected file copied"): return
        if not check(job.captured_devices.is_empty() and not storage.has_file(Case.FILENAME), "old dossier untouched"): return
        if not check(job.copy_explorer_files(Case.PHONE_ID, source, ["pc_agenda"])["copied"].is_empty(), "wrong device file blocked"): return
        if not check(explorer.selected.is_empty(), "selection cleared after copy"): return
        job.disconnect_explorer(source)
        explorer._tick()
        if not check(not explorer.connection_ok and explorer.copy_button.disabled, "disconnected UI"): return
        explorer.free()
    var terminal := Terminal.new()
    terminal.header = Label.new()
    terminal.add_child(terminal.header)
    terminal.content = VBoxContainer.new()
    root.add_child(terminal.content)
    terminal.hacking_service = {"residential": job}
    terminal.terminal_source = "esp32"
    if not check(job.connect_network("esp32"), "terminal integration session"): return
    terminal._select_residential_device(Case.PHONE_ID)
    if not check(terminal.content.get_child_count() == 1 and terminal.content.get_child(0) is Explorer, "J actually opens the new explorer"): return
    terminal._leave_residential_explorer()
    if not check(terminal.selected_residential_device.is_empty() and not job.has_network_session("esp32"), "J disconnect returns to network screen"): return
    terminal.content.free()
    terminal.free()
    world.free()
    print("RESIDENTIAL_EXPLORER_OK")
    quit()
