extends "res://tests/persistence/test_drone_persistence.gd"

const Station = preload("res://scripts/buildings/props/drone_repair_station.gd")
const CombinedAdapter = preload("res://scripts/core/persistence/adapters/drone_maintenance_save_adapter.gd")
const FinanceService = preload("res://scripts/finance/finance_service.gd")
const FinanceAdapter = preload("res://scripts/core/persistence/adapters/finance_save_adapter.gd")
const Manager = preload("res://scripts/core/persistence/save_manager.gd")
const Registry = preload("res://scripts/core/persistence/save_registry.gd")
const Transaction = preload("res://scripts/finance/transaction.gd")

var station: Station
var finance: FinanceService
var maintenance: CombinedAdapter
var financial: FinanceAdapter


func check_rejected(registry: Registry, candidate: Dictionary, label: String) -> void:
    var before := registry.export_states()
    check(not registry.restore_states(candidate), label)
    check(registry.export_states() == before and not registry.rollback_failed, label + " without mutation")


func run_tests() -> void:
    create_test_world()
    for index in range(180):
        await physics_frame
        if adapter.can_capture():
            break
    if not adapter.can_capture():
        check(false, "Settled physical drone required")
        quit(1)
        return

    finance = FinanceService.new()
    finance.name = "FinanceService"
    world.add_child(finance)
    station = Station.new()
    station.name = "RepairStation"
    world.add_child(station)
    station.bind_services()
    station.maintenance_notifications_enabled = false
    station.maintenance_ui_enabled = false
    station.economy_enabled = true
    station.first_repair_used = false
    maintenance = CombinedAdapter.new(adapter, station)
    financial = FinanceAdapter.new(finance)
    check(maintenance.can_capture(), "Baseline station and drone bound")
    check(station.persistence_managed, "Managed saves own repair entitlement")

    var manager := Manager.new()
    root.add_child(manager)
    check(manager.configure_directory("user://maintenance_persistence_test"), "Isolated maintenance save directory")
    check(manager.register_system("finance", financial, 10), "Finance independently registered")
    check(manager.register_system("drone", maintenance, 20), "Aircraft and maintenance registered as one system")
    var probe := RollbackProbe.new()
    check(manager.register_system("zz_probe", probe, 30), "Rollback probe registered")

    var bank = finance.get_bank_wallet()
    check(bank.deposit("test:initial", 100000, "Saldo de teste"), "Seed bank")
    var initial_balance: int = bank.get_balance()
    fill_damage()
    check(drone.store_equipment() and inventory.store_drone(drone), "Damaged drone collected")
    var idle := maintenance.export_save_state()
    check(maintenance.validate_save_state(idle), "Idle damaged snapshot valid")
    check(idle["maintenance"]["order"].is_empty(), "No order before maintenance")
    var prefs_existed := FileAccess.file_exists(Station.SAVE_PATH)
    var prefs_before := FileAccess.get_file_as_bytes(Station.SAVE_PATH) if prefs_existed else PackedByteArray()

    station.request_panel_repair(false)
    check(drone.repair_in_progress and not station.repair_timer.is_stopped(), "First free repair started")
    check(station.first_repair_used and bank.get_balance() == initial_balance, "First free entitlement consumed without charging")
    check(station.active_order["duration"] == Station.FIRST_FREE_DURATION, "First free takes 120 seconds")
    station.repair_timer.start(77.0)
    station.repair_timer.wait_time = Station.FIRST_FREE_DURATION
    var free := maintenance.export_save_state()
    check(maintenance.validate_save_state(free), "Active first free order valid")
    check(free["maintenance"]["order"]["remaining"] == 77.0, "Capture remaining free repair time")
    check(adapter.export_save_state().is_empty(), "Standalone drone still blocks unfinished maintenance")
    check(manager.save_game(), "Save active free order to disk")
    station.repair_timer.stop()
    station.complete_repair()
    check(drone.get_integrity() == 100.0 and station.completed, "Free maintenance really completes")
    check(manager.load_game(), "Load active free order after completion")
    check(drone.repair_in_progress and drone.get_integrity() == 47.5, "Loading does not repair before timer")
    check(station.repair_timer.time_left == 77.0 and station.repair_timer.wait_time == 120.0, "Restore timer and original progress denominator")
    check(maintenance.export_save_state() == free, "Exact free order restored")
    check(bank.get_balance() == initial_balance, "Free order reloaded at no cost")
    check(FileAccess.file_exists(Station.SAVE_PATH) == prefs_existed, "Managed maintenance creates no independent preference file")
    if prefs_existed:
        check(FileAccess.get_file_as_bytes(Station.SAVE_PATH) == prefs_before, "Legacy preferences unchanged")
    check(not drone.deploy_equipment(drone.global_transform), "Deployment remains blocked during saved maintenance")

    # Reject mismatched live state before it can overwrite the save.
    drone.repair_in_progress = false
    check(not manager.save_game(), "Reject timer without active aircraft lock")
    drone.repair_in_progress = true
    station.starting = true
    check(not manager.save_game(), "Reject in-flight payment transaction")
    station.starting = false
    check(manager.load_game(), "Rejections preserve previous disk save")

    station.repair_timer.stop()
    station.complete_repair()
    fill_damage()
    var expected_cost := station.get_full_cost()
    check(expected_cost == 13125, "Paid cost follows saved aircraft damage")
    station.request_panel_repair(false)
    check(drone.repair_in_progress and station.active_order["cost"] == expected_cost, "Paid maintenance starts")
    var payment: String = station.active_order["payment_id"]
    check(bank.has_transaction(payment) and bank.get_balance() == initial_balance - expected_cost, "Exactly one matching debit recorded")
    station.repair_timer.start(11.0)
    station.repair_timer.wait_time = Station.FULL_DURATION
    var paid_snapshot := manager.registry.export_states()
    check(paid_snapshot["ok"], "Cross-system verification accepts actual debit")
    if not paid_snapshot["ok"]:
        quit(1)
        return
    var paid: Dictionary = paid_snapshot["systems"]
    check(manager.save_game(), "Save active paid order to disk")
    var debit_count: int = bank.get_transaction_count()

    var candidate := paid.duplicate(true)
    candidate["drone"]["maintenance"]["order"]["payment_id"] = "drone_repair:missing"
    check_rejected(manager.registry, candidate, "Reject unknown payment")
    candidate = paid.duplicate(true)
    candidate["drone"]["maintenance"]["order"]["remaining"] = 31.0
    check_rejected(manager.registry, candidate, "Reject remaining time beyond duration")
    candidate = paid.duplicate(true)
    candidate["drone"]["aircraft"]["charging"] = true
    check_rejected(manager.registry, candidate, "Reject simultaneous charging and repair")
    candidate = paid.duplicate(true)
    candidate["drone"]["maintenance"]["order"]["cost"] += 1
    check_rejected(manager.registry, candidate, "Reject wrong repair cost")
    candidate = paid.duplicate(true)
    candidate["drone"]["maintenance"]["first_repair_used"] = false
    check_rejected(manager.registry, candidate, "Reject paid repair without consumed entitlement")
    candidate = paid.duplicate(true)
    candidate["drone"]["maintenance"]["completed"] = true
    check_rejected(manager.registry, candidate, "Reject order already marked complete")
    candidate = paid.duplicate(true)
    candidate["finance"]["bank"]["transactions"][-1]["description"] = "Outra compra"
    check_rejected(manager.registry, candidate, "Reject unrelated debit")
    var without_finance := Registry.new()
    check(without_finance.register_system("drone", maintenance), "Isolated registry configured")
    check(not without_finance.export_states()["ok"], "Cannot persist paid order without finance")

    station.repair_timer.stop()
    station.complete_repair()
    check(not drone.repair_in_progress and station.active_order.is_empty(), "Completion clears active order and lock")
    check(manager.load_game(), "Restore paid order from disk")
    check(manager.load_game(), "Repeated load succeeds")
    check(bank.get_transaction_count() == debit_count and bank.get_balance() == initial_balance - expected_cost, "Repeated loads never charge twice")
    check(station.active_order["payment_id"] == payment and station.repair_timer.time_left == 11.0, "Same payment identity and remaining time")
    check(station.repair_timer.wait_time == Station.FULL_DURATION, "Paid duration restored")

    # A failure after drone/finance restore must recover both systems even
    # when the alternative save contains a different financial history.
    candidate = paid.duplicate(true)
    candidate["zz_probe"]["value"] = 99
    candidate["drone"] = idle
    candidate["finance"]["bank"]["transactions"].pop_back()
    candidate["finance"]["bank"]["balance"] = initial_balance
    probe.reject = 99
    check(not manager.registry.restore_states(candidate), "Late restore failure triggers rollback")
    check(not manager.registry.rollback_failed, "Reverse rollback succeeds")
    check(manager.registry.export_states()["systems"] == paid, "Rollback restores active paid order and exact ledger")
    probe.reject = -1

    station.repair_timer.stop()
    station.complete_repair()
    check(drone.get_integrity() == 100.0 and bank.get_transaction_count() == debit_count, "Paid order completes without another debit")
    var broken := adapter.export_save_state()
    broken["damage"]["integrity"] = 0.0
    broken["damage"]["destroyed"] = true
    broken["damage"]["motor_health"] = [0.0, 0.0, 0.0, 0.0]
    check(adapter.restore_save_state(broken), "Destroyed stored aircraft established")
    station.request_panel_repair(true)
    check(station.active_order["type"] == "emergency" and station.active_order["duration"] == 300.0, "Emergency repair takes 300 seconds")
    station.repair_timer.start(153.0)
    station.repair_timer.wait_time = Station.EMERGENCY_DURATION
    var emergency := maintenance.export_save_state()
    check(maintenance.validate_save_state(emergency), "Emergency order stored")
    check(manager.save_game(), "Save emergency order")
    station.repair_timer.stop()
    station.complete_repair()
    check(drone.get_integrity() == Station.EMERGENCY_INTEGRITY, "Emergency completes only to 40 percent")
    check(manager.load_game(), "Resume emergency order")
    check(maintenance.export_save_state() == emergency, "Exact emergency timer and damage restored")
    check(drone.damage_system.destroyed and drone.repair_in_progress, "Destroyed state retained until repair completes")
    check(bank.get_transaction_count() == debit_count, "Emergency never debits account")

    # Verify actual timer signal resumes and finishes only once.
    station.repair_timer.start(0.05)
    station.repair_timer.wait_time = Station.EMERGENCY_DURATION
    await station.repair_timer.timeout
    check(station.completed and station.active_order.is_empty() and not drone.repair_in_progress, "Resumed timer completes automatically")
    check(drone.get_integrity() == 40.0, "Resumed emergency repair target preserved")
    check(manager.save_game(), "Save completed order")
    check(manager.load_game(), "Load completed order")
    check(station.repair_timer.is_stopped() and station.active_order.is_empty() and station.completed, "Completed order never restarts")
    check(manager.registry.export_states()["ok"] and bank.get_transaction_count() == debit_count, "Final synchronized state valid")

    print("===== DRONE MAINTENANCE PERSISTENCE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    await process_frame
    manager.free()
    world.free()
    quit(0 if failed == 0 else 1)
