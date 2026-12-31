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
        if not check(job.connect_network(source), "connect " + source): return
        var explorer := Explorer.new()
        root.add_child(explorer)
        explorer.configure(job, job.get_devices(source)[0], source)
        var started: int = explorer.started_ms
        explorer._open_folder("Mensagens")
        var file := explorer.contents.find_child("File_phone_clara", true, false) as Button
        var check_box := explorer.contents.find_child("Select_phone_clara", true, false) as CheckBox
        var open := explorer.contents.find_child("Open_phone_clara", true, false) as Button
        if not check(is_instance_valid(file) and is_instance_valid(open) and is_instance_valid(check_box), "separate controls"): return
        file.pressed.emit()
        if not check(explorer.selected.has("phone_clara") and check_box.button_pressed and explorer.opened_file.is_empty(), "row selects without opening"): return
        file.pressed.emit()
        if not check(explorer.selected.is_empty() and not check_box.button_pressed and explorer.opened_file.is_empty(), "row deselects"): return
        check_box.button_pressed = true
        if not check(explorer.selected.has("phone_clara") and not explorer.copy_button.disabled, "checkbox selects"): return
        var card := check_box.get_parent().get_parent() as PanelContainer
        if not check((card.get_theme_stylebox("panel") as StyleBoxFlat).border_color == Color("#7fffd0"), "selection highlighted"): return
        open.pressed.emit()
        if not check(explorer.opened_file == "phone_clara" and explorer.selected.has("phone_clara"), "Abrir previews without changing selection"): return
        explorer._close_file()
        var restored := explorer.contents.find_child("Select_phone_clara", true, false) as CheckBox
        if not check(restored.button_pressed and explorer.started_ms == started and not explorer.clock.is_stopped(), "selection and timer retained"): return
        restored.button_pressed = false
        var open_again := explorer.contents.find_child("Open_phone_clara", true, false) as Button
        open_again.pressed.emit()
        if not check(explorer.opened_file == "phone_clara" and explorer.selected.is_empty(), "opening unselected file does not select"): return
        explorer._close_file()
        var file_again := explorer.contents.find_child("File_phone_clara", true, false) as Button
        file_again.pressed.emit()
        explorer._copy()
        var copied := explorer.contents.find_child("File_phone_clara", true, false) as Button
        var copied_open := explorer.contents.find_child("Open_phone_clara", true, false) as Button
        if not check(copied.disabled and not copied_open.disabled and explorer.selected.is_empty(), "copied file cannot be selected but can open"): return
        job.disconnect_explorer(source)
        explorer._tick()
        if not check(explorer.copy_button.disabled, "disconnected copy blocked"): return
        explorer.free()
    world.free()
    print("RASTRO_SELECTION_OK")
    quit()
