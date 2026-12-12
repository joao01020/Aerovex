extends RefCounted

signal destination_changed
signal destination_reached

const ARRIVAL_DISTANCE := 3.0

var has_destination: bool = false
var destination := Vector2.ZERO
var route := PackedVector2Array()


func set_destination(position: Vector2) -> void:
    if not position.is_finite():
        return

    destination = position
    has_destination = true
    route.clear()

    destination_changed.emit()


func clear_destination() -> void:
    has_destination = false
    destination = Vector2.ZERO
    route.clear()

    destination_changed.emit()


func set_route(points: PackedVector2Array) -> void:
    route = points.duplicate()


func get_distance(origin: Vector2) -> float:
    if not has_destination:
        return 0.0

    return origin.distance_to(destination)


func get_route_distance() -> float:
    var distance := 0.0

    for i in range(1, route.size()):
        distance += route[i - 1].distance_to(route[i])

    return distance


func check_arrival(position: Vector2) -> bool:
    if not has_destination:
        return false

    if get_distance(position) > ARRIVAL_DISTANCE:
        return false

    clear_destination()
    destination_reached.emit()

    return true
