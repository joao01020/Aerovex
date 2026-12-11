extends RefCounted

signal changed

enum Type {
    MISSION_TARGET,
    RETURN_POINT,
    CUSTOM
}

var waypoint_id: String
var title: String
var position: Vector3
var waypoint_type: Type

var arrival_radius: float
var active: bool = true


func _init(
    id: String,
    label: String,
    world_position: Vector3,
    type: Type = Type.MISSION_TARGET,
    radius: float = 5.0
) -> void:
    waypoint_id = id.strip_edges()
    title = label
    position = world_position
    waypoint_type = type

    arrival_radius = (
        maxf(0.1, radius)
        if is_finite(radius)
        else 5.0
    )


func is_valid() -> bool:
    return (
        not waypoint_id.is_empty()
        and not title.strip_edges().is_empty()
        and position.is_finite()
        and is_finite(arrival_radius)
        and arrival_radius > 0.0
    )


func get_map_position() -> Vector2:
    return Vector2(position.x, position.z)


func get_horizontal_distance(
    origin: Vector3
) -> float:
    if not origin.is_finite() or not is_valid():
        return INF

    return Vector2(
        origin.x,
        origin.z
    ).distance_to(get_map_position())


func get_spatial_distance(
    origin: Vector3
) -> float:
    if not origin.is_finite() or not is_valid():
        return INF

    return origin.distance_to(position)


func has_arrived(
    origin: Vector3,
    use_height: bool = false
) -> bool:
    if not active or not is_valid():
        return false

    var distance: float

    if use_height:
        distance = get_spatial_distance(origin)
    else:
        distance = get_horizontal_distance(origin)

    return distance <= arrival_radius


func update_position(
    world_position: Vector3
) -> bool:
    if not world_position.is_finite():
        return false

    if position == world_position:
        return false

    position = world_position

    changed.emit()

    return true


func set_active(value: bool) -> void:
    if active == value:
        return

    active = value

    changed.emit()


func get_information() -> Dictionary:
    return {
        "id": waypoint_id,
        "title": title,
        "position": position,
        "map_position": get_map_position(),
        "type": waypoint_type,
        "arrival_radius": arrival_radius,
        "active": active
    }
