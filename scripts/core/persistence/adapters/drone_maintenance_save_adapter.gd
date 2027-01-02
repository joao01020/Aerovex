extends RefCounted
## Aircraft and its repair order form one transactional persistence unit.
## Finance remains a separate system; the registry verifies their dependency
## before writing or restoring any system.

const AircraftAdapter = preload("res://scripts/core/persistence/adapters/drone_save_adapter.gd")
const Station = preload("res://scripts/buildings/props/drone_repair_station.gd")
const Transaction = preload("res://scripts/finance/transaction.gd")

var aircraft: AircraftAdapter
var station: Station


func _init(drone_adapter: AircraftAdapter, repair_station: Station) -> void:
    aircraft = drone_adapter
    station = repair_station
    if is_instance_valid(station):
        station.persistence_managed = true


func dependencies_available() -> bool:
    return (
        is_instance_valid(aircraft)
        and aircraft.dependencies_available()
        and is_instance_valid(station)
        and station.is_node_ready()
        and station.can_interact()
        and station.drone == aircraft.drone
        and station.inventory == aircraft.inventory
        and is_instance_valid(station.repair_timer)
        and station.repair_timer.is_inside_tree()
    )


func can_capture() -> bool:
    if not dependencies_available() or station.starting:
        return false
    if not aircraft.can_capture(true):
        return false
    var active := not station.repair_timer.is_stopped()
    if active != aircraft.drone.repair_in_progress:
        return false
    if active != (not station.active_order.is_empty()):
        return false
    if active and (
        not station.owns_drone()
        or aircraft.drone.charging_connected
        or station.repair_timer.paused
        or station.repair_timer.time_left <= 0.0
    ):
        return false
    return true


func export_save_state() -> Dictionary:
    if not can_capture():
        return {}
    var order := station.active_order.duplicate(true)
    if not order.is_empty():
        order["remaining"] = float(station.repair_timer.time_left)
    var data := {
        "version": 1,
        "aircraft": aircraft.export_aircraft_state(true),
        "maintenance": {
            "first_repair_used": station.first_repair_used,
            "completed": station.completed,
            "target_integrity": float(station.target_integrity),
            "transaction_sequence": station.transaction_sequence,
            "order": order
        }
    }
    return data if validate_save_state(data) else {}


func validate_save_state(data: Dictionary) -> bool:
    if not dependencies_available() or data.size() != 3:
        return false
    if not data.get("version") is int or data["version"] != 1:
        return false
    if not data.get("aircraft") is Dictionary or not aircraft.validate_save_state(data["aircraft"]):
        return false
    if not data.get("maintenance") is Dictionary:
        return false
    var maintenance: Dictionary = data["maintenance"]
    if maintenance.size() != 5:
        return false
    for key in ["first_repair_used", "completed"]:
        if not maintenance.get(key) is bool:
            return false
    if not maintenance.get("transaction_sequence") is int or maintenance["transaction_sequence"] < 0:
        return false
    if not maintenance.get("target_integrity") is float or maintenance["target_integrity"] not in [100.0, Station.EMERGENCY_INTEGRITY]:
        return false
    if not maintenance.get("order") is Dictionary:
        return false
    var order: Dictionary = maintenance["order"]
    if order.is_empty():
        return true
    if order.size() != 7 or maintenance["completed"]:
        return false
    if not order.get("type") is String or order["type"] not in ["full", "emergency"]:
        return false
    if not order.get("cost") is int or order["cost"] < 0 or order["cost"] > 25000:
        return false
    if not order.get("payment_id") is String or not order.get("first_free") is bool:
        return false
    if not order.get("target") is float or order["target"] != maintenance["target_integrity"]:
        return false
    if not aircraft.valid_float(order.get("duration"), 0.01, Station.EMERGENCY_DURATION):
        return false
    if not aircraft.valid_float(order.get("remaining"), 0.000000001, order["duration"]):
        return false
    var saved: Dictionary = data["aircraft"]
    if saved["location"] != "stored" or saved["charging"]:
        return false
    var integrity: float = saved["damage"]["integrity"]
    if integrity >= order["target"]:
        return false
    if order["cost"] == 0:
        if not order["payment_id"].is_empty():
            return false
    else:
        if not order["payment_id"].begins_with("drone_repair:") or maintenance["transaction_sequence"] <= 0:
            return false
    if order["type"] == "emergency":
        return (
            not order["first_free"]
            and order["cost"] == 0
            and order["target"] == Station.EMERGENCY_INTEGRITY
            and order["duration"] == Station.EMERGENCY_DURATION
        )
    if order["target"] != 100.0:
        return false
    if order["first_free"]:
        return (
            maintenance["first_repair_used"]
            and order["cost"] == 0
            and order["duration"] == Station.FIRST_FREE_DURATION
        )
    if order["duration"] != Station.FULL_DURATION:
        return false
    if not station.economy_enabled:
        return order["cost"] == 0
    return (
        maintenance["first_repair_used"]
        and order["cost"] > 0
        and order["cost"] == clampi(int(ceil((100.0 - integrity) * Station.COST_PER_POINT)), 0, 25000)
    )


func validate_save_dependencies(data: Dictionary, systems: Dictionary) -> bool:
    # This is validated against the candidate snapshot, not the live wallet.
    # Reverse-order rollback therefore never depends on restoration priority.
    var order: Dictionary = data["maintenance"]["order"]
    if order.is_empty() or order["cost"] == 0:
        return true
    var finance: Variant = systems.get("finance")
    if not finance is Dictionary or not finance.get("bank") is Dictionary:
        return false
    var rows: Variant = finance["bank"].get("transactions")
    if not rows is Array:
        return false
    var matches := 0
    for row in rows:
        if not row is Dictionary:
            return false
        if row.get("id") == order["payment_id"]:
            if (
                row.get("type") != Transaction.Type.DEBIT
                or row.get("amount") != order["cost"]
                or row.get("description") != "Manutenção do drone"
            ):
                return false
            matches += 1
    return matches == 1


func restore_save_state(data: Dictionary) -> bool:
    if not can_capture() or not validate_save_state(data):
        return false
    # Base method has no await, callbacks that charge, or repair completion.
    # If it refuses the snapshot, the station has not been changed.
    if not aircraft.restore_aircraft_state(data["aircraft"], true):
        return false
    var maintenance: Dictionary = data["maintenance"]
    station.repair_timer.stop()
    station.first_repair_used = maintenance["first_repair_used"]
    station.completed = maintenance["completed"]
    station.target_integrity = maintenance["target_integrity"]
    station.transaction_sequence = maintenance["transaction_sequence"]
    station.pending_quote.clear()
    station.confirmation_until = 0
    station.starting = false
    station.active_order = maintenance["order"].duplicate(true)
    if not station.active_order.is_empty():
        var remaining: float = station.active_order["remaining"]
        station.active_order.erase("remaining")
        aircraft.drone.repair_in_progress = true
        station.repair_timer.start(remaining)
        # Preserve the original denominator for maintenance progress UI.
        station.repair_timer.wait_time = station.active_order["duration"]
    # UI is refreshed after the entire game transaction commits, not here.
    return true
