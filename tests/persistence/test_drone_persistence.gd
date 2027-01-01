extends SceneTree

const Drone = preload("res://scripts/flight/drone.gd")
const Damage = preload("res://scripts/systems/damage_system.gd")
const Visual = preload("res://scripts/aircraft/drone_visual.gd")
const Effects = preload("res://scripts/effects/crash_effects.gd")
const Telemetry = preload("res://scripts/telemetry/flight_telemetry.gd")
const Inventory = preload("res://scripts/inventory/player_inventory.gd")
const Adapter = preload("res://scripts/core/persistence/adapters/drone_save_adapter.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const StorageAdapter = preload("res://scripts/core/persistence/adapters/drone_storage_save_adapter.gd")
const AircraftState = preload("res://scripts/aircraft/aircraft_state.gd")
const Battery = preload("res://scripts/aircraft/drone_battery.gd")

class RollbackProbe extends RefCounted:
    var value := 1
    var reject := -1

    func export_save_state() -> Dictionary:
        return {"value": value}

    func validate_save_state(data: Dictionary) -> bool:
        return data.size() == 1 and data.get("value") is int

    func restore_save_state(data: Dictionary) -> bool:
        value = data["value"]
        return value != reject


var passed := 0
var failed := 0
var events := 0
var world: Node3D
var drone: Drone
var telemetry: Telemetry
var inventory: Inventory
var adapter: Adapter


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        failed += 1
        printerr("[FAIL] ", label)


func create_test_world() -> void:
    world = Node3D.new()
    world.name = "DronePersistenceFixture"
    root.add_child(world)
    current_scene = world

    var floor_body := StaticBody3D.new()
    var floor_shape := CollisionShape3D.new()
    var floor_box := BoxShape3D.new()
    floor_box.size = Vector3(200.0, 0.2, 200.0)
    floor_shape.shape = floor_box
    floor_body.position = Vector3(0.0, -0.1, 0.0)
    floor_body.add_child(floor_shape)
    world.add_child(floor_body)

    # Use the production scripts, with a minimal physical test environment.
    drone = Drone.new()
    drone.name = "Drone"
    drone.position = Vector3(4.0, 0.19, 6.0)
    drone.rotation.y = 0.4
    drone.collision_layer = 1
    drone.collision_mask = 1
    var collider := CollisionShape3D.new()
    collider.name = "Collision"
    var box := BoxShape3D.new()
    box.size = Vector3(0.6, 0.3, 0.6)
    collider.shape = box
    drone.add_child(collider)

    var damage := Damage.new()
    damage.name = "DamageSystem"
    drone.add_child(damage)
    var visual := Visual.new()
    visual.name = "DroneVisual"
    drone.add_child(visual)
    var effects := Effects.new()
    effects.name = "CrashEffects"
    drone.add_child(effects)
    world.add_child(drone)

    drone.set_controls_enabled(false)
    drone.damaged_recovery_enabled = true
    drone.battery_failsafe.enabled = true
    drone.repair_station_enabled = true

    inventory = Inventory.new()
    inventory.name = "PlayerInventory"
    world.add_child(inventory)
    telemetry = Telemetry.new()
    telemetry.name = "Telemetry"
    telemetry.drone = drone
    world.add_child(telemetry)
    # Battery steps in the test are explicit, so snapshots do not advance
    # by incidental physics frames while assertions are running.
    telemetry.set_physics_process(false)
    telemetry.drone_status_enabled = true
    adapter = Adapter.new(drone, telemetry, inventory)


func fill_damage() -> void:
    drone.damage_system.integrity = 47.5
    drone.damage_system.motor_health.assign([55.0, 18.0, 91.0, 80.0])
    drone.damage_system.impact_count = 7
    drone.damage_system.last_impact = 5.5
    drone.damage_system.impact_cooldown = 0.2


func reject(data: Dictionary, expected: Dictionary, label: String) -> void:
    check(not adapter.validate_save_state(data), label)
    check(not adapter.restore_save_state(data) and adapter.export_save_state() == expected, label + " without mutation")


func run_tests() -> void:
    create_test_world()
    for index in range(180):
        await physics_frame
        if adapter.can_capture():
            break

    check(adapter.dependencies_available(), "Production drone dependencies available")
    check(adapter.can_capture(), "Ground contact permits stable save")
    var initial := adapter.export_save_state()
    check(adapter.validate_save_state(initial), "Initial grounded snapshot valid")
    if initial.is_empty():
        printerr("[FAIL] Cannot settle physical drone")
        quit(1)
        return

    fill_damage()
    telemetry.battery.remaining_wh = 23.125
    telemetry.battery.percentage = 23.125 / Battery.CAPACITY_WH * 100.0
    drone.set_battery_percentage(telemetry.battery.percentage)
    telemetry.flight_time = 148.75
    telemetry.status_elapsed = 0.025
    drone.flight_mode = Drone.FlightMode.SPORT
    drone.has_launch_position = true
    drone.last_launch_position = Vector3(4, 0.3, 6)
    drone.return_to_home.home_valid = true
    drone.return_to_home.home = Vector3(9, 1, -15)

    var landed := adapter.export_save_state()
    check(adapter.validate_save_state(landed), "Complete damaged drone snapshot")
    var independent := adapter.export_save_state()
    independent["damage"]["motor_health"][0] = 100.0
    independent["position"][0] = -900.0
    check(adapter.export_save_state() == landed, "Snapshot copies do not mutate aircraft")

    inventory.inventory_changed.connect(func() -> void: events += 1)
    inventory.selection_changed.connect(func() -> void: events += 1)
    drone.aircraft_state.state_changed.connect(func(_previous: int, _current: int) -> void: events += 1)
    drone.damage_system.drone_destroyed.connect(func() -> void: events += 1)
    drone.damage_system.impact_detected.connect(func(_intensity: float, _damage: float) -> void: events += 1)

    check(adapter.restore_save_state(initial), "Restore earlier undamaged state")
    check(adapter.restore_save_state(landed), "Restore damaged aircraft")
    check(adapter.export_save_state() == landed, "Exact rested state round trip")
    check(drone.damage_system.integrity == 47.5, "Preserve structural damage")
    check(drone.damage_system.motor_health == [55.0, 18.0, 91.0, 80.0], "Preserve four motor health values")
    check(telemetry.battery.remaining_wh == 23.125, "Preserve exact battery energy")
    check(is_equal_approx(drone.battery_failsafe.percentage, telemetry.battery.percentage), "Synchronize battery failsafe")
    check(telemetry.flight_time == 148.75, "Preserve flight time")
    check(drone.flight_mode == Drone.FlightMode.SPORT, "Preserve selected flight mode")
    check(drone.last_launch_position == Vector3(4, 0.3, 6) and drone.return_to_home.home == Vector3(9, 1, -15), "Preserve launch and home")
    check(drone.aircraft_state.current == AircraftState.State.DISARMED and not drone.controls_enabled, "Motors remain disarmed")
    check(drone.get_rotor_power() == 0.0, "No active rotor power")
    check(not drone.drone_visual.rotors[0].get_child(1).visible, "Damaged first blade hidden")
    check(not drone.drone_visual.rotors[1].get_child(3).visible, "Critical second blade hidden")
    check(drone.drone_visual.rotors[2].get_child(1).visible, "Healthy blades retained")
    check(drone.crash_effects.debris_objects.is_empty() and drone.crash_effects.detached_blades.is_empty(), "No crash debris replayed")
    check(events == 0, "No gameplay signals during restore")

    drone.aircraft_state.current = AircraftState.State.FLYING
    check(adapter.export_save_state().is_empty(), "Reject airborne save")
    check(not adapter.restore_save_state(landed), "Reject airborne load")
    drone.aircraft_state.current = AircraftState.State.ARMED
    check(adapter.export_save_state().is_empty(), "Reject armed save")
    drone.aircraft_state.current = AircraftState.State.DISARMED
    drone.controls_enabled = true
    check(adapter.export_save_state().is_empty(), "Require player control mode")
    drone.controls_enabled = false
    drone.reset_requested = true
    check(adapter.export_save_state().is_empty(), "Reject save during reset")
    drone.reset_requested = false
    drone.recovery_requested = true
    check(adapter.export_save_state().is_empty(), "Reject save during recovery")
    drone.recovery_requested = false
    drone.linear_velocity = Vector3(2, 0, 0)
    check(adapter.export_save_state().is_empty(), "Reject moving aircraft")
    drone.linear_velocity = Vector3.ZERO
    drone.grounded = false
    drone.recovery_supported = false
    check(adapter.export_save_state().is_empty(), "Reject unsupported falling aircraft")
    drone.grounded = true

    # Normal gameplay collection, followed by snapshot/restore.
    var layer := drone.collision_layer
    var mask := drone.collision_mask
    check(drone.store_equipment(), "Production store_equipment still works")
    check(adapter.export_save_state().is_empty(), "Reject inconsistent inventory ownership")
    check(inventory.store_drone(drone), "Collect the existing physical drone")
    drone.charging_connected = true
    telemetry.charging_elapsed = 0.45
    var stored := adapter.export_save_state()
    check(adapter.validate_save_state(stored), "Stored charging snapshot valid")
    var quiet := events
    check(adapter.restore_save_state(landed), "Restore physical drone onto ground")
    check(not inventory.has_drone() and not drone.stored and drone.visible and not drone.freeze, "World drone is visible and physical")
    check(drone.collision_layer == layer and drone.collision_mask == mask, "Original collision masks restored")
    check(adapter.restore_save_state(stored), "Restore stored charging drone")
    check(inventory.stored_drone == drone and drone.stored, "One existing drone linked to inventory")
    check(drone.freeze and not drone.visible and drone.collision_layer == 0 and drone.collision_mask == 0, "Stored aircraft has no visible or collision presence")
    check(drone.charging_connected and telemetry.charging_elapsed == 0.45, "Preserve charging connection and timing")
    check(adapter.export_save_state() == stored, "Exact stored round trip")
    check(events == quiet, "No inventory events during ownership restore")
    var previous_energy := telemetry.battery.remaining_wh
    telemetry.advance_drone_charging(5.0)
    check(telemetry.battery.remaining_wh > previous_energy, "Real charging resumes")
    check(not drone.deploy_equipment(drone.global_transform), "Deployment blocked while charging")
    drone.repair_in_progress = true
    check(adapter.export_save_state().is_empty(), "Reject save during active repair")
    check(not adapter.restore_save_state(stored), "Reject load during active repair")
    drone.repair_in_progress = false

    var wreck := landed.duplicate(true)
    wreck["location"] = "wreck"
    wreck["damage"]["destroyed"] = true
    wreck["damage"]["integrity"] = 0.0
    wreck["damage"]["motor_health"] = [0.0, 0.0, 0.0, 0.0]
    wreck["battery_wh"] = 0.0
    check(adapter.restore_save_state(wreck), "Restore settled destroyed drone")
    check(drone.damage_system.destroyed and drone.requires_repair() and drone.aircraft_state.current == AircraftState.State.DESTROYED, "Destroyed status preserved")
    check(drone.get_rotor_power() == 0.0 and telemetry.battery.percentage == 0.0, "Exhausted wreck stays exhausted")
    check(drone.can_be_collected(), "Restored wreck remains recoverable")
    check(drone.crash_effects.debris_objects.is_empty(), "Destroyed restoration does not spawn debris")
    check(adapter.export_save_state() == wreck, "Exact wreck round trip")

    check(drone.store_equipment() and inventory.store_drone(drone), "Collect restored wreck")
    var stored_wreck := adapter.export_save_state()
    check(adapter.validate_save_state(stored_wreck), "Stored wreck snapshot valid")
    check(not drone.deploy_equipment(drone.global_transform), "Destroyed deployment blocked")
    check(adapter.restore_save_state(landed) and adapter.restore_save_state(stored_wreck), "Restore stored wreck without free repair")
    check(drone.requires_repair() and inventory.stored_drone == drone, "Stored damaged ownership preserved")
    check(adapter.restore_save_state(landed), "Return to operational damaged snapshot")

    var tipped := landed.duplicate(true)
    tipped["location"] = "supported"
    var tipped_basis := Basis(Vector3.FORWARD, PI * 0.5)
    tipped["basis"] = adapter.encode_vector(tipped_basis.x) + adapter.encode_vector(tipped_basis.y) + adapter.encode_vector(tipped_basis.z)
    check(adapter.restore_save_state(tipped), "Restore tipped but resting drone")
    check(drone.is_tipped_over() and drone.recovery_supported and not drone.grounded, "Tipped orientation and support retained")
    check(adapter.export_save_state() == tipped, "Exact tipped round trip")
    check(adapter.restore_save_state(landed), "Restore upright resting snapshot")

    var exhausted := landed.duplicate(true)
    exhausted["battery_wh"] = 0.0
    check(adapter.restore_save_state(exhausted), "Restore depleted operational drone")
    drone.toggle_arming()
    check(drone.aircraft_state.current == AircraftState.State.DISARMED and drone.battery_failsafe.exhausted(), "Empty battery prevents arming")
    check(adapter.restore_save_state(landed), "Restore previous nonzero battery")

    var invalid := landed.duplicate(true)
    invalid["battery_wh"] = 78.0
    reject(invalid, landed, "Reject excessive battery")
    invalid = landed.duplicate(true)
    invalid["battery_wh"] = 23
    reject(invalid, landed, "Reject incorrectly typed battery")
    invalid = landed.duplicate(true)
    invalid["position"][1] = INF
    reject(invalid, landed, "Reject nonfinite position")
    invalid = landed.duplicate(true)
    invalid["basis"][0] = 0.0
    reject(invalid, landed, "Reject scaled or malformed basis")
    invalid = landed.duplicate(true)
    invalid["damage"]["motor_health"] = [100.0]
    reject(invalid, landed, "Reject missing motor health")
    invalid = landed.duplicate(true)
    invalid["damage"]["motor_health"][0] = -1.0
    reject(invalid, landed, "Reject negative motor health")
    invalid = landed.duplicate(true)
    invalid["damage"]["integrity"] = 0.0
    reject(invalid, landed, "Reject inconsistent destroyed state")
    invalid = landed.duplicate(true)
    invalid["charging"] = true
    reject(invalid, landed, "Reject charging while deployed")
    invalid = landed.duplicate(true)
    invalid["location"] = "flying"
    reject(invalid, landed, "Reject unsupported location")
    invalid = landed.duplicate(true)
    invalid["flight_mode"] = 12
    reject(invalid, landed, "Reject invalid flight mode")
    invalid = landed.duplicate(true)
    invalid["home"]["position"] = [1, 2, 3]
    reject(invalid, landed, "Reject malformed home position")
    invalid = landed.duplicate(true)
    invalid["extra"] = true
    reject(invalid, landed, "Reject unexpected schema fields")

    run_storage_tests()
    run_manager_tests(landed, stored_wreck)

    # The deployed body must still settle on an actual floor after loading.
    check(adapter.restore_save_state(landed), "Restore grounded pose before physics resume")
    for index in range(4):
        await physics_frame
    for index in range(120):
        await physics_frame
        if drone.grounded and drone.linear_velocity.length() <= 0.25:
            break
    check(drone.grounded and drone.global_position.distance_to(adapter.decode_vector(landed["position"])) < 0.1, "Physics resumes near original resting pose")

    print("===== DRONE PERSISTENCE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    current_scene = null
    world.free()
    quit(0 if failed == 0 else 1)


func run_storage_tests() -> void:
    var source := Storage.new(64)
    var saved := StorageAdapter.new(source)
    check(saved.validate_save_state(saved.export_save_state()), "Empty virtual storage valid")
    source.write_file("credentials.txt", "acesso: teste")
    source.write_file("evidence.txt", "evidência")
    var expected := saved.export_save_state()
    check(saved.validate_save_state(expected), "Virtual files snapshot valid")
    var destination := Storage.new(64)
    var target := StorageAdapter.new(destination)
    destination.write_file("old.txt", "old")
    var quiet := events
    destination.storage_changed.connect(func() -> void: events += 1)
    check(target.restore_save_state(expected), "Restore virtual drone files")
    check(target.export_save_state() == expected, "Exact virtual file round trip")
    check(destination.get_used_space() == source.get_used_space(), "UTF-8 storage accounting preserved")
    check(not destination.has_file("old.txt"), "Obsolete virtual file removed")
    check(events == quiet, "No transfer events on load")
    check(not destination.write_file("credentials.txt", "duplicate"), "Duplicate virtual file rejected")
    check(not target.restore_save_state({"capacity": 64, "files": {"../escape": "data"}}), "Reject invalid filename")
    check(not target.restore_save_state({"capacity": 64, "files": {"big.txt": "x".repeat(65)}}), "Reject over-capacity file")
    check(not target.restore_save_state({"capacity": 64, "files": {"empty.txt": ""}}), "Reject empty file")
    check(not target.restore_save_state({"capacity": 64, "files": {"bad.txt": 123}}), "Reject non-text file")
    check(not target.restore_save_state({"capacity": 128, "files": {}}), "Reject capacity upgrade through save")
    check(target.export_save_state() == expected, "Invalid storage restore preserves files")


func run_manager_tests(landed: Dictionary, stored_wreck: Dictionary) -> void:
    var path := "res://scripts/core/persistence/save_manager.gd"
    if not ResourceLoader.exists(path):
        print("[FIXTURE] SaveManager unavailable; disk integration not run")
        return

    var script: Script = load(path)
    var inventory_script: Script = load("res://scripts/core/persistence/adapters/inventory_save_adapter.gd")
    if script == null or inventory_script == null:
        check(false, "Production SaveManager dependencies")
        return

    var manager = script.new()
    root.add_child(manager)
    var inventory_adapter = inventory_script.new(inventory)
    var storage := Storage.new()
    storage.write_file("evidence.txt", "Evidence preserved")
    var storage_adapter := StorageAdapter.new(storage)
    var probe := RollbackProbe.new()
    inventory.store_equipment("wifi_adapter")
    check(adapter.restore_save_state(stored_wreck), "Prepare stored wreck for disk")
    var expected := adapter.export_save_state()
    var inventory_expected: Dictionary = inventory_adapter.export_save_state()
    var storage_expected := storage_adapter.export_save_state()
    check(manager.configure_directory("user://drone_persistence_" + str(Time.get_ticks_usec())), "Configure isolated disk")
    var inventory_registered: bool = manager.register_system("inventory", inventory_adapter, 30)
    var drone_registered: bool = manager.register_system("drone", adapter, 40)
    var storage_registered: bool = manager.register_system("drone_storage", storage_adapter, 50)
    var probe_registered: bool = manager.register_system("test_rollback_probe", probe, 60)
    check(inventory_registered and drone_registered and storage_registered and probe_registered, "Register all three real adapters and rollback probe")
    if inventory_registered and drone_registered and storage_registered and probe_registered:
        var saved: bool = manager.save_game()
        check(saved, "Save drone inventory and file storage to disk")
        if saved:
            check(adapter.restore_save_state(landed), "Mutate drone after disk save")
            inventory.remove_equipment("wifi_adapter")
            storage.clear()
            drone.repair_in_progress = true
            check(not manager.save_game(), "Unstable repair cannot overwrite existing save")
            drone.repair_in_progress = false
            var live_drone := adapter.export_save_state()
            var live_inventory: Dictionary = inventory_adapter.export_save_state()
            var live_storage := storage_adapter.export_save_state()
            probe.value = 2
            probe.reject = 1
            check(not manager.load_game(), "Detect later system restoration failure")
            check(not manager.restoration_compromised and probe.value == 2, "Registry rollback remains healthy")
            check(adapter.export_save_state() == live_drone and not inventory.has_drone(), "Rollback restores deployed aircraft")
            check(inventory_adapter.export_save_state() == live_inventory, "Rollback restores inventory")
            check(storage_adapter.export_save_state() == live_storage, "Rollback restores virtual storage")
            probe.reject = -1
            check(manager.load_game(), "Load drone inventory and file storage from disk")
            check(adapter.export_save_state() == expected, "Disk preserves exact drone state")
            check(inventory_adapter.export_save_state() == inventory_expected and inventory.stored_drone == drone, "Disk preserves inventory ownership and items")
            check(storage_adapter.export_save_state() == storage_expected, "Disk preserves virtual storage")
            check(drone.requires_repair(), "Paid repair cannot be bypassed by loading a wreck")
    manager.free()
