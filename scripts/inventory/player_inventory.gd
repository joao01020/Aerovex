extends Node

signal inventory_changed

var stored_drone: RigidBody3D = null


func has_drone() -> bool:
    return is_instance_valid(stored_drone)


func store_drone(drone: RigidBody3D) -> bool:
    if has_drone():
        return false

    if not is_instance_valid(drone):
        return false

    stored_drone = drone
    inventory_changed.emit()

    return true


func release_drone() -> RigidBody3D:
    if not has_drone():
        return null

    var drone := stored_drone

    stored_drone = null
    inventory_changed.emit()

    return drone
