extends SceneTree
const Case = preload("res://scripts/investigations/residential_case.gd")
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const Service = preload("res://scripts/investigations/residential_investigation.gd")
const Network = preload("res://scripts/network/network_service.gd")
const Scanner = preload("res://scripts/network/network_scanner.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const ScannerHUD = preload("res://scripts/ui/network_scanner_hud.gd")
const TerminalHUD = preload("res://scripts/ui/hacking_terminal_hud.gd")
const Router = preload("res://scripts/network/virtual_router.gd")

class Drone extends Node3D:
    var stored := false
    func is_stored() -> bool: return stored
    func get_aircraft_status() -> String: return "FLYING"

class Inventory extends Node:
    var owned := false
    func has_equipment(id: String) -> bool: return owned and id == "board-001"

class Filesystem extends RefCounted:
    var files := {}
    func is_directory(_path: String) -> bool: return true
    func exists(path: String) -> bool: return files.has(path)
    func write_file(path: String, content: String) -> bool:
        files[path] = content
        return true

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool, label: String) -> bool:
    if not condition:
        push_error("FAIL: " + label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func find_home(results: Array[Dictionary]) -> Dictionary:
    for result in results:
        if result["id"] == Case.ROUTER_ID:
            return result
    return {}

func run() -> void:
    # Inject state in memory only, without reading/writing any player progress.
    Markers._loaded = true
    Markers._started = {}
    Markers._finished = {}
    Markers._nogueira_phase = "ready"
    var world := Node3D.new()
    root.add_child(world)
    var net := Network.new()
    net.initialized = true
    world.add_child(net)
    if not check(Case.install(net.registry) and Case.install(net.registry) and net.registry.get_device_count() == 4, "registration: router plus three devices, no duplicates"): return
    if not check(net.registry.get_connected_devices(Case.ROUTER_ID).size() == 3, "three linked devices"): return
    if not check(Case.NETWORK_PROFILES.size() == 4 and Case.network_security()["label"] == "Vulnerável", "residential profiles"): return
    var router = net.registry.get_device(Case.ROUTER_ID)
    var drone := Drone.new()
    world.add_child(drone)
    drone.global_position = router.world_position
    var player := Node3D.new()
    world.add_child(player)
    player.global_position = router.world_position + Vector3(1, 0, 0)
    var inventory := Inventory.new()
    world.add_child(inventory)
    var svc := Service.new()
    svc.configure(drone, net, Storage.new(), player, inventory)
    world.add_child(svc)
    var scanner := Scanner.new()
    scanner.start()
    if not check(scanner.update(0.0, drone.global_position, net), "first scan"): return
    if not check(not scanner.update(0.1, drone.global_position, net), "no extra scan before 250 ms"): return
    var data := find_home(scanner.get_results())
    if not check(not data.is_empty() and data["network_name"] == "CasaDosNogueira", "SSID"): return
    inventory.owned = true
    for phase in ["ready", "playing", "pending", "deferred"]:
        Markers._nogueira_phase = phase
        data = find_home(net.scan_networks(drone.global_position))
        if not check(not data["accessible"] and data["residential_devices"].is_empty() and not svc.connect_network("drone") and not svc.connect_network("esp32"), "locked: " + phase): return
    Markers._nogueira_phase = "continued"
    var terminal := TerminalHUD.new()
    if not check(is_instance_valid(terminal), "J script compiles"): return
    terminal.free()
    var hud := ScannerHUD.new()
    # No _ready/onready or scene dependencies needed for the pure renderer.
    hud.create_interface()
    for observer in [drone, player]:
        if not check(scanner.update(0.25, observer.global_position, net), "scan by observer"): return
        data = find_home(scanner.get_results())
        var devices: Array = data["residential_devices"]
        if not check(data["accessible"] and devices.size() == 3, "visible after Continue"): return
        if not check(devices[0]["id"] == Case.PHONE_ID and devices[0]["accessible"] and devices[0]["ip"] == "192.168.1.104", "Eduardo vulnerable"): return
        if not check(devices[1]["id"] == Case.PC_ID and devices[1]["accessible"], "family computer vulnerable"): return
        if not check(devices[2]["id"] == Case.MARINA_PHONE_ID and not devices[2]["accessible"] and Case.device_evidence(Case.MARINA_PHONE_ID).is_empty(), "Marina protected"): return
        hud._refresh_nogueira_devices(scanner.get_results())
        if not check(hud.nogueira_device_rows[2].text.contains("PROTEGIDO"), "H row for protected device"): return
    hud.free()
    # Existing network result is not modified by the residential branch.
    var other := Router.new("other_test_router", "Other", router.world_position, 18.0, Router.SecurityLevel.STANDARD)
    if not check(net.registry.register_device(other), "another network registered"): return
    var unchanged := false
    for result in net.scan_networks(drone.global_position):
        if result["id"] == "other_test_router":
            unchanged = result["accessible"] and not result.has("residential_devices")
    if not check(unchanged, "other network unaffected"): return
    var weak := find_home(net.scan_networks(router.world_position + Vector3(15, 0, 0)))
    if not check(not weak.is_empty() and not weak["accessible"] and weak["residential_devices"].is_empty(), "weak signal blocks discovery"): return
    inventory.owned = false
    if not check(not svc.connect_network("esp32"), "ESP32 inventory required"): return
    inventory.owned = true
    for source in ["drone", "esp32"]:
        var job := Service.new()
        job.configure(drone, net, Storage.new(), player, inventory)
        world.add_child(job)
        drone.stored = source == "esp32"
        if not check(job.connect_network(source) and job.get_devices(source).size() == 3, "terminal connection: " + source): return
        var view := TerminalHUD.new()
        view.header = Label.new()
        view.add_child(view.header)
        view.content = VBoxContainer.new()
        view.add_child(view.content)
        view.hacking_service = {"residential": job}
        view.terminal_source = source
        view.show_residential_trace()
        var marina_label := false
        var marina_button := false
        for child in view.content.get_children():
            if child is Label and child.text.contains("Marina") and child.text.contains("PROTEGIDO"):
                marina_label = true
            if child is Button and child.text.to_lower().contains("marina"):
                marina_button = true
        view.free()
        if not check(marina_label and not marina_button, "J protected row has no access button: " + source): return
        if not check(not job.start_capture(Case.MARINA_PHONE_ID, source) and not job.start_capture("unknown", source), "backend blocks protected/unknown: " + source): return
        if not check(job.start_capture(Case.PHONE_ID, source), "start capture: " + source): return
        var observer: Node3D = player if source == "esp32" else drone
        var original_position := observer.global_position
        observer.global_position += Vector3(100, 0, 0)
        job._capture_tick()
        if not check(job.state == Service.State.INTERRUPTED and job.timer.is_stopped(), "signal interruption: " + source): return
        observer.global_position = original_position
        if not check(job.connect_network(source) and job.start_capture(Case.PHONE_ID, source), "retry: " + source): return
        for i in range(20):
            job._capture_tick()
        if not check(job.captured_devices.size() == 1 and not job.has_capture(source), "one of two captures: " + source): return
        if not check(not job.start_capture(Case.PHONE_ID, source) and job.start_capture(Case.PC_ID, source), "no duplicate, second capture: " + source): return
        for i in range(20):
            job._capture_tick()
        if not check(job.has_capture(source) and job.timer.is_stopped(), "2/2 evidence packet: " + source): return
        var fs := Filesystem.new()
        if source == "drone":
            if not check(not job.transfer(fs, true, source).success, "drone recovery required for USB"): return
            drone.stored = true
        if not check(not job.transfer(fs, false, source).success and job.transfer(fs, true, source).success, "virtual USB transfer: " + source): return
        if not check(fs.exists(Service.DESTINATION), "existing destination preserved"): return
    Markers._finished[Markers.NOGUEIRA_ID] = true
    if not check(not Case.discovery_unlocked() and not svc.connect_network("esp32"), "finished case stays closed"): return
    world.free()
    print("NOGUEIRA_V2_TESTS_OK")
    quit()
