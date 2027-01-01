extends SceneTree

const Inventory = preload("res://scripts/inventory/player_inventory.gd")
const Adapter = preload("res://scripts/core/persistence/adapters/inventory_save_adapter.gd")

var passed := 0
var failed := 0
var inventory_events := 0
var selection_events := 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)


func reject(adapter: Adapter, data: Dictionary, expected: Dictionary, description: String) -> void:
    check(not adapter.validate_save_state(data), description)
    check(not adapter.restore_save_state(data) and adapter.export_save_state() == expected, description + " without mutation")


func run_tests() -> void:
    var source := Inventory.new()
    root.add_child(source)
    var source_adapter := Adapter.new(source)
    var empty := source_adapter.export_save_state()

    check(source_adapter.can_capture(), "Inventory available")
    check(source_adapter.validate_save_state(empty), "Valid empty inventory")
    check(source.store_mission_item("mission_usb"), "Collect mission USB")
    check(source.store_mission_item("evidence:01"), "Collect evidence")
    check(source.store_equipment("wifi_adapter"), "Collect equipment")
    check(source.store_equipment("placa:eletrônica"), "Preserve Unicode ID")
    check(source.store_equipment("mission_usb"), "Categories remain independent")

    var expected := source_adapter.export_save_state()
    check(source_adapter.validate_save_state(expected), "Valid populated inventory")
    check(expected["mission_items"] == ["mission_usb", "evidence:01"], "Mission IDs and order exported")
    check(expected["equipment"] == ["wifi_adapter", "placa:eletrônica", "mission_usb"], "Equipment IDs and order exported")

    var exported := source_adapter.export_save_state()
    exported["mission_items"].clear()
    exported["equipment"].append("fake_item")
    check(source_adapter.export_save_state() == expected, "Export protects live inventory")

    var destination := Inventory.new()
    root.add_child(destination)
    var adapter := Adapter.new(destination)
    destination.store_mission_item("obsolete")
    destination.store_equipment("obsolete")
    var drone := RigidBody3D.new()
    root.add_child(drone)
    destination.store_drone(drone)
    destination.select_drone()
    destination.inventory_open = true

    destination.inventory_changed.connect(func() -> void: inventory_events += 1)
    destination.selection_changed.connect(func() -> void: selection_events += 1)

    check(adapter.restore_save_state(expected), "Restore complete inventory")
    check(adapter.export_save_state() == expected, "Exact inventory round trip")
    check(not destination.has_mission_item("obsolete"), "Remove obsolete mission item")
    check(not destination.has_equipment("obsolete"), "Remove obsolete equipment")
    check(destination.has_mission_item("mission_usb") and destination.has_mission_item("evidence:01"), "Restore mission item membership")
    check(destination.has_equipment("wifi_adapter") and destination.has_equipment("placa:eletrônica"), "Restore equipment membership")
    check(destination.stored_drone == drone and destination.has_drone(), "Physical drone ownership untouched")
    check(destination.is_drone_selected(), "Drone selection untouched")
    check(destination.inventory_open, "Transient inventory UI untouched")
    check(inventory_events == 0 and selection_events == 0, "No pickup or selection events during restore")

    check(not destination.store_mission_item("mission_usb"), "Duplicate mission pickup rejected")
    check(not destination.store_equipment("wifi_adapter"), "Duplicate equipment pickup rejected")
    check(inventory_events == 0, "Duplicate pickup emits no event")

    var tampered := expected.duplicate(true)
    tampered["mission_items"].append("mission_usb")
    reject(adapter, tampered, expected, "Reject duplicate mission ID")
    tampered = expected.duplicate(true)
    tampered["equipment"].append("wifi_adapter")
    reject(adapter, tampered, expected, "Reject duplicate equipment ID")
    tampered = {"mission_items": ["  "], "equipment": []}
    reject(adapter, tampered, expected, "Reject blank ID")
    tampered = {"mission_items": [], "equipment": [""]}
    reject(adapter, tampered, expected, "Reject empty ID")
    tampered = {"mission_items": [1], "equipment": []}
    reject(adapter, tampered, expected, "Reject numeric ID")
    tampered = {"mission_items": [], "equipment": [null]}
    reject(adapter, tampered, expected, "Reject null ID")
    tampered = {"mission_items": [], "equipment": {}}
    reject(adapter, tampered, expected, "Reject invalid equipment container")
    tampered = {"mission_items": [], "equipment": [[]]}
    reject(adapter, tampered, expected, "Reject nested arrays")
    tampered = {"mission_items": []}
    reject(adapter, tampered, expected, "Reject missing section")
    tampered = {"mission_items": [], "equipment": [], "stored_drone": true}
    reject(adapter, tampered, expected, "Reject unauthorized fields")
    check(inventory_events == 0 and selection_events == 0, "Invalid restore emits no events")

    var restored_input := expected.duplicate(true)
    check(adapter.restore_save_state(restored_input), "Restore independent input")
    restored_input["equipment"].clear()
    check(adapter.export_save_state() == expected, "Restore does not retain input arrays")

    check(adapter.restore_save_state(empty), "Restore empty inventory")
    check(destination.get_equipment().is_empty() and destination.get_mission_items().is_empty(), "Empty restore clears both categories")
    check(destination.stored_drone == drone, "Empty restore retains drone")
    check(inventory_events == 0, "Empty restore emits no events")
    check(adapter.restore_save_state(expected), "Restore populated inventory again")
    check(destination.remove_equipment("wifi_adapter"), "Normal equipment removal still works")
    check(destination.store_equipment("wifi_adapter"), "Normal equipment addition still works")
    check(inventory_events == 2, "Normal inventory signals preserved")
    check(destination.remove_mission_item("mission_usb"), "Normal mission item removal still works")
    check(inventory_events == 3, "Normal mission item signal preserved")

    # Restore and save a new state without a consumed item.
    check(source.remove_mission_item("mission_usb"), "Consume mission item")
    check(not source_adapter.export_save_state()["mission_items"].has("mission_usb"), "Removed item absent from snapshot")

    run_manager_integration(source_adapter, adapter)
    var released := Inventory.new()
    var released_adapter := Adapter.new(released)
    released.free()
    check(not released_adapter.can_capture(), "Freed inventory detected")
    check(released_adapter.export_save_state().is_empty(), "Freed inventory cannot export")
    check(not released_adapter.restore_save_state(expected), "Freed inventory cannot restore")

    source.free()
    destination.free()
    drone.free()

    print("===== INVENTORY PERSISTENCE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    quit(0 if failed == 0 else 1)


func run_manager_integration(source: Adapter, destination: Adapter) -> void:
    var manager_path := "res://scripts/core/persistence/save_manager.gd"
    if not ResourceLoader.exists(manager_path):
        print("[FIXTURE] SaveManager unavailable; disk integration not run")
        return

    var script: Script = load(manager_path)
    var finance_script: Script = load("res://scripts/finance/finance_service.gd")
    var finance_adapter_script: Script = load("res://scripts/core/persistence/adapters/finance_save_adapter.gd")
    if script == null or finance_script == null or finance_adapter_script == null:
        check(false, "Load production persistence dependencies")
        return

    var manager = script.new()
    root.add_child(manager)
    var finance = finance_script.new()
    root.add_child(finance)
    var finance_adapter = finance_adapter_script.new(finance)
    check(finance.reward_mission("inventory_fixture", 184000, "Inventory test"), "Prepare financial state")

    var directory := "user://inventory_persistence_" + str(Time.get_ticks_usec())
    check(manager.configure_directory(directory), "Use isolated disk storage")

    var finance_registered: bool = manager.register_system("finance", finance_adapter, 20)
    var inventory_registered: bool = manager.register_system("inventory", source, 30)
    check(finance_registered, "Register finance with inventory")
    check(inventory_registered, "Register inventory adapter")
    if finance_registered and inventory_registered:
        var expected := source.export_save_state()
        var finance_expected: Dictionary = finance_adapter.export_save_state()
        var saved: bool = manager.save_game()
        check(saved, "Save inventory and finance together")
        if saved:
            check(manager.unregister_system("inventory"), "Unregister old inventory")
            check(manager.register_system("inventory", destination, 30), "Register new inventory")
            finance.wallet.deposit("test:extra", 100, "Extra credit")
            destination.inventory.store_mission_item("new_item")
            var events_before := inventory_events
            var selections_before := selection_events
            check(manager.load_game(), "Load inventory and finance together")
            check(destination.export_save_state() == expected, "Disk restores exact inventory contents")
            check(finance_adapter.export_save_state() == finance_expected, "Disk restores exact financial contents")
            check(not destination.inventory.has_mission_item("mission_usb"), "Consumed item stays absent from inventory")
            check(not destination.inventory.has_mission_item("new_item"), "Unsaved item absent after load")
            check(inventory_events == events_before and selection_events == selections_before, "Disk restore remains silent")

            # A missing live target must not overwrite a valid save.
            var unavailable := Inventory.new()
            var unavailable_adapter := Adapter.new(unavailable)
            check(manager.unregister_system("inventory"), "Unregister loaded inventory")
            check(manager.register_system("inventory", unavailable_adapter, 30), "Register temporary inventory")
            unavailable.free()
            check(not manager.save_game(), "Missing inventory cannot overwrite disk")
            check(manager.unregister_system("inventory"), "Unregister unavailable inventory")
            check(manager.register_system("inventory", destination, 30), "Register available inventory again")
            check(manager.load_game() and destination.export_save_state() == expected, "Failed capture preserves saved data")

    manager.free()
    finance.free()
