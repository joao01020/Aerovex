extends SceneTree
const Case = preload("res://scripts/investigations/residential_case.gd")
const Investigation = preload("res://scripts/investigations/residential_investigation.gd")
const Scanner = preload("res://scripts/network/network_scanner.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")

class Drone extends Node3D:
    var stored := false
    var stationary := true
    func is_stored() -> bool:
        return stored
    func can_be_collected() -> bool:
        return stationary

class Network extends Node:
    var registry = preload("res://scripts/network/network_registry.gd").new()
    var initialized := true
    func get_registry():
        return registry
    func scan_networks(position: Vector3) -> Array[Dictionary]:
        return registry.scan_networks(position)

class Inventory extends Node:
    var owned := false
    func has_equipment(id: String) -> bool:
        return owned and id == "board-001"

class Filesystem extends RefCounted:
    var files := {}
    func is_directory(_path: String) -> bool:
        return true
    func exists(path: String) -> bool:
        return files.has(path)
    func write_file(path: String, content: String) -> bool:
        files[path] = content
        return true

func _initialize() -> void:
    call_deferred("run")

func check(value: bool, description: String) -> bool:
    if not value:
        push_error("FAIL: " + description)
        quit(1)
        return false
    print("PASS: ", description)
    return true

func run() -> void:
    # Simulate the choice only in this test process, never in the player's save.
    var markers = preload("res://scripts/investigations/investigation_marker_state.gd")
    markers._loaded = true
    markers._nogueira_phase = "continued"
    markers._started = {"residence_a": true}
    markers._finished = {}
    var world := Node3D.new()
    root.add_child(world)
    var drone := Drone.new()
    world.add_child(drone)
    var network := Network.new()
    world.add_child(network)
    if not check(Case.install(network.registry), "register residence"): return
    if not check(Case.install(network.registry) and network.registry.get_device_count() == 4, "no duplicate registration"): return
    var router = network.registry.get_device(Case.ROUTER_ID)
    drone.global_position = router.world_position
    if not check(network.registry.scan_networks(drone.global_position).size() == 1, "scan network"): return
    if not check(network.registry.get_connected_devices(Case.ROUTER_ID).size() == 3, "three connected devices"): return
    var inv := Investigation.new()
    inv.configure(drone, network, Storage.new())
    world.add_child(inv)
    var scanner := Scanner.new()
    scanner.start()
    if not check(scanner.update(0.0, drone.global_position, network) and scanner.get_results()[0]["network_name"] == "CasaDosNogueira", "drone network scan"): return
    if not check(scanner.update(0.25, router.world_position + Vector3(2,0,0), network) and scanner.get_network_count() == 1, "portable network scan"): return
    scanner.stop()
    drone.stationary = false
    if not check(inv.get_conditions()["valid"], "airborne capture conditions"): return
    if not check(not inv.start_capture(Case.PHONE_ID), "requires simulated connection"): return
    if not check(inv.connect_network() and inv.get_devices().size() == 3, "connect and enumerate devices"): return
    if not check(inv.start_capture(Case.PHONE_ID), "start phone capture"): return
    for i in 10:
        inv._capture_tick()
    drone.global_position += Vector3(100,0,0)
    inv._capture_tick()
    if not check(inv.state == Investigation.State.INTERRUPTED and inv.timer.is_stopped(), "interruption on signal loss"): return
    drone.global_position = router.world_position
    if not check(inv.connect_network() and inv.start_capture(Case.PHONE_ID), "retry phone capture"): return
    for i in 20:
        inv._capture_tick()
    if not check(inv.captured_devices.size() == 1 and not inv.has_capture(), "one device captured"): return
    if not check(not inv.start_capture(Case.PHONE_ID), "no duplicate device capture"): return
    if not check(inv.start_capture(Case.PC_ID), "start computer capture"): return
    for i in 20:
        inv._capture_tick()
    if not check(inv.has_capture() and inv.timer.is_stopped(), "full dossier ready"): return
    var fs := Filesystem.new()
    if not check(not inv.transfer(fs, true).success, "requires drone recovery"): return
    drone.stored = true
    if not check(not inv.transfer(fs, false).success, "requires USB connection"): return
    if not check(inv.transfer(fs, true).success and fs.exists(Investigation.DESTINATION), "transfer dossier"): return
    if not check(not inv.transfer(fs, true).success and not inv.start_capture(Case.PC_ID), "no duplicate capture or transfer"): return
    # Complete a second isolated case using only the portable ESP32.
    var player := Node3D.new()
    world.add_child(player)
    player.global_position = router.world_position
    var inventory := Inventory.new()
    world.add_child(inventory)
    var portable := Investigation.new()
    portable.configure(drone, network, Storage.new(), player, inventory)
    world.add_child(portable)
    if not check(not portable.connect_network("esp32"), "ESP32 required in inventory"): return
    inventory.owned = true
    if not check(portable.connect_network("esp32") and portable.get_devices("esp32").size() == 3, "ESP32 connects while drone stored"): return
    if not check(portable.start_capture(Case.PHONE_ID, "esp32"), "ESP32 captures phone"): return
    player.global_position += Vector3(100,0,0)
    portable._capture_tick()
    if not check(portable.state == Investigation.State.INTERRUPTED, "ESP32 signal loss"): return
    player.global_position = router.world_position
    if not check(portable.connect_network("esp32") and portable.start_capture(Case.PHONE_ID, "esp32"), "ESP32 retry"): return
    for i in 20:
        portable._capture_tick()
    if not check(portable.start_capture(Case.PC_ID, "esp32"), "ESP32 captures computer"): return
    for i in 20:
        portable._capture_tick()
    if not check(portable.has_capture("esp32") and not portable.has_capture("drone"), "package belongs to ESP32"): return
    var fs2 := Filesystem.new()
    if not check(not portable.transfer(fs2, true, "drone").success, "wrong USB source rejected"): return
    if not check(not portable.transfer(fs2, false, "esp32").success, "ESP32 USB required"): return
    if not check(portable.transfer(fs2, true, "esp32").success, "ESP32 USB transfer"): return
    world.queue_free()
    await process_frame
    quit()
