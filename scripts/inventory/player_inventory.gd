extends Node

signal inventory_changed
signal selection_changed

var stored_drone: RigidBody3D = null
var drone_selected: bool = false
var inventory_open: bool = false


func has_drone() -> bool:
    return is_instance_valid(stored_drone)


func is_drone_selected() -> bool:
    return has_drone() and drone_selected


func select_drone() -> bool:
    if not has_drone():
        return false

    drone_selected = true
    selection_changed.emit()

    return true


func clear_selection() -> void:
    drone_selected = false
    selection_changed.emit()


func toggle_drone_selection() -> void:
    if is_drone_selected():
        clear_selection()
    else:
        select_drone()


func store_drone(drone: RigidBody3D) -> bool:
    if has_drone():
        return false

    if not is_instance_valid(drone):
        return false

    stored_drone = drone
    drone_selected = false

    inventory_changed.emit()
    selection_changed.emit()

    return true


func release_drone() -> RigidBody3D:
    if not has_drone():
        return null

    var drone := stored_drone

    stored_drone = null
    drone_selected = false

    inventory_changed.emit()
    selection_changed.emit()

    return drone


var _mission_items: Dictionary = {}


func has_mission_item(item_id: String) -> bool:
    return _mission_items.has(item_id)


func store_mission_item(item_id: String) -> bool:
    if item_id.strip_edges().is_empty():
        return false

    if has_mission_item(item_id):
        return false

    _mission_items[item_id] = true

    inventory_changed.emit()

    return true


func remove_mission_item(item_id: String) -> bool:
    if not has_mission_item(item_id):
        return false

    _mission_items.erase(item_id)

    inventory_changed.emit()

    return true


func get_mission_items() -> Array[String]:
    var result: Array[String] = []

    for item_id in _mission_items:
        result.append(str(item_id))

    return result


var _equipment: Dictionary = {}


func has_equipment(item_id: String) -> bool:
    return _equipment.has(item_id)


func store_equipment(item_id: String) -> bool:
    if item_id.strip_edges().is_empty():
        return false

    if has_equipment(item_id):
        return false

    _equipment[item_id] = true

    inventory_changed.emit()

    return true


func remove_equipment(item_id: String) -> bool:
    if not has_equipment(item_id):
        return false

    _equipment.erase(item_id)

    inventory_changed.emit()

    return true


func get_equipment() -> Array[String]:
    var result: Array[String] = []

    for item_id in _equipment:
        result.append(str(item_id))

    return result
