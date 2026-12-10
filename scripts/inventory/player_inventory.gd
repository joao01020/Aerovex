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
