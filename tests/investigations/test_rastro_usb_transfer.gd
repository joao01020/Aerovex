extends SceneTree
const Case = preload("res://scripts/investigations/residential_case.gd")
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const Service = preload("res://scripts/investigations/residential_investigation.gd")
const Net = preload("res://scripts/network/network_registry.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const Filesystem = preload("res://scripts/computer/core/virtual_filesystem.gd")
const Devices = preload("res://scripts/computer/applications/devices.gd")
const Manager = preload("res://scripts/computer/core/device_manager.gd")

class Network extends Node:
    var registry = Net.new()
    var initialized := true
    func get_registry(): return registry

class Drone extends Node3D:
    var stored := false
    func is_stored() -> bool: return stored
    func get_aircraft_status() -> String: return "FLYING"

class Inventory extends Node:
    var owned := true
    func has_equipment(id: String) -> bool: return owned and id == "board-001"

class Operation extends RefCounted:
    func has_capture() -> bool: return false

class Hacking extends Node:
    var residential
    var operation := Operation.new()

class USBDevice extends RefCounted:
    var device_id: String
    var connected := false
    var port := ""
    var device_type := "Serial"
    func _init(id: String): device_id = id
    func connect_to_port(value: String) -> bool:
        connected = true
        port = value
        return true
    func disconnect_from_port() -> bool:
        connected = false
        port = ""
        return true
    func get_information() -> Dictionary:
        return {"id":device_id, "name":device_id, "connected":connected, "port":port, "manufacturer":"Test", "type":device_type, "firmware":"1", "baud_rate":115200}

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
    if not check(Case.install(network.registry), "registered residence"): return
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
    var drone_storage := Storage.new()
    job.configure(drone, network, drone_storage, player, inventory)
    world.add_child(job)
    var fs := Filesystem.new()
    var before_state: int = job.state
    if not check(job.connect_network("drone"), "drone virtual session"): return
    var copy: Dictionary = job.copy_explorer_files(Case.PHONE_ID, "drone", ["phone_work", "phone_clara"])
    if not check(copy["copied"].size() == 2, "drone captures chosen files"): return
    job.disconnect_explorer("drone")
    if not check(job.connect_network("esp32"), "esp32 virtual session"): return
    copy = job.copy_explorer_files(Case.PC_ID, "esp32", ["pc_agenda"])
    if not check(copy["copied"].size() == 1, "esp32 captures independently"): return
    copy = job.copy_explorer_files(Case.MARINA_PHONE_ID, "esp32", ["phone_clara"])
    if not check(copy["copied"].is_empty(), "protected device stays inaccessible"): return
    job.disconnect_explorer("esp32")
    drone_storage.write_file("corporate_capture.txt", "mission-only")
    drone_storage.write_file("residence_a_unknown.txt", "not a catalog entry")
    var root_path := "/home/player/Downloads/CasaDosNogueira"
    var phone_path := root_path + "/Celular_de_Eduardo/Mensagens/Conversa_Clara.txt"
    var work_path := root_path + "/Celular_de_Eduardo/Mensagens/Grupo_Trabalho.txt"
    var pc_path := root_path + "/Computador_da_familia/Documentos/Agenda.txt"
    if not check(job.list_collected_files("drone", fs).size() == 2 and job.list_collected_files("esp32", fs).size() == 1, "only captured catalog files listed"): return
    if not check(not job.list_collected_files("drone", fs)[0].has("content"), "metadata only in list"): return
    if not check(not job.transfer_collected_files(fs, false, "esp32")["success"] and not fs.exists(root_path), "USB required"): return
    if not check(not job.transfer_collected_files(fs, true, "drone")["success"], "drone must be stored"): return
    inventory.owned = false
    if not check(not job.transfer_collected_files(fs, true, "esp32")["success"], "board inventory required"): return
    inventory.owned = true
    drone.stored = true
    if not check(not job.transfer_collected_files(fs, true, "unknown")["success"], "unknown source rejected"): return
    # Access after investigation closes: no active Wi-Fi session is needed.
    Markers._finished = {"residence_a": true}
    var hacking := Hacking.new()
    hacking.residential = job
    world.add_child(hacking)
    var manager := Manager.new()
    manager.register_device(USBDevice.new("drone-001"))
    manager.register_device(USBDevice.new("board-001"))
    var ui := Devices.new()
    root.add_child(ui)
    ui.initialize(manager, fs, null, hacking)
    ui.selected_id = "drone-001"
    ui.render_information()
    if not check(not ui.rastro_usb_button.visible, "UI transfer hidden before connection"): return
    manager.connect_device("drone-001")
    if not check(ui.rastro_usb_button.visible and not ui.rastro_usb_button.disabled, "drone USB button ready"): return
    ui.rastro_usb_button.pressed.emit()
    if not check(fs.is_file(phone_path) and fs.is_file(work_path) and not fs.exists(pc_path), "drone UI transfers only drone files"): return
    if not check(fs.read_file(phone_path) == drone_storage.read_file("residence_a_phone_clara.txt")["content"], "original copied bytes preserved"): return
    if not check(ui.rastro_usb_button.disabled and job.list_collected_files("drone", fs)[0]["status"] == "downloaded", "duplicate button disabled"): return
    var again := job.transfer_collected_files(fs, true, "drone")
    if not check(again["success"] and again["already"].size() == 2 and again["transferred"].is_empty(), "repeat is idempotent"): return
    fs.write_file(work_path, "player edited")
    again = job.transfer_collected_files(fs, true, "drone")
    if not check(not again["success"] and again["failed"].size() == 1 and fs.read_file(work_path) == "player edited", "existing edits preserved"): return
    ui.selected_id = "board-001"
    manager.connect_device("board-001")
    ui.render_information()
    if not check(ui.rastro_usb_button.visible and not ui.rastro_usb_button.disabled, "ESP32 button ready"): return
    ui.rastro_usb_button.pressed.emit()
    if not check(fs.is_file(pc_path) and fs.read_file(pc_path) == job.esp32_storage.read_file("residence_a_pc_agenda.txt")["content"], "ESP32 transfer to correct folder"): return
    if not check(not fs.exists("/home/player/Downloads/corporate_capture.txt") and drone_storage.has_file("corporate_capture.txt") and job.state == before_state, "mission files and state untouched"): return
    if not check(drone_storage.has_file("residence_a_phone_clara.txt") and job.esp32_storage.has_file("residence_a_pc_agenda.txt"), "equipment originals retained"): return
    manager.disconnect_device("board-001")
    if not check(not ui.rastro_usb_button.visible, "disconnected UI hides USB action"): return
    ui.free()
    world.free()
    print("RASTRO_USB_TRANSFER_OK")
    quit()
