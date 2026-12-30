extends Resource

enum Level {
    FULL,
    SIMPLIFIED,
    DISTANT
}

@export var simplified_distance: float = 72.0
@export var distant_distance: float = 144.0
@export var hysteresis: float = 8.0


func is_valid() -> bool:
    return (
        is_finite(simplified_distance)
        and is_finite(distant_distance)
        and is_finite(hysteresis)
        and simplified_distance > 0.0
        and distant_distance > simplified_distance
        and hysteresis >= 0.0
        and hysteresis < simplified_distance
        and hysteresis * 2.0 <
            distant_distance - simplified_distance
    )


func select_level(
    distance: float,
    current_level: int = -1
) -> int:
    if not is_valid():
        return Level.FULL

    if not is_finite(distance) or distance < 0.0:
        return Level.FULL

    match current_level:
        Level.FULL:
            if distance >= distant_distance + hysteresis:
                return Level.DISTANT

            if distance >= simplified_distance + hysteresis:
                return Level.SIMPLIFIED

            return Level.FULL

        Level.SIMPLIFIED:
            if distance < simplified_distance - hysteresis:
                return Level.FULL

            if distance >= distant_distance + hysteresis:
                return Level.DISTANT

            return Level.SIMPLIFIED

        Level.DISTANT:
            if distance < simplified_distance - hysteresis:
                return Level.FULL

            if distance < distant_distance - hysteresis:
                return Level.SIMPLIFIED

            return Level.DISTANT

    if distance >= distant_distance:
        return Level.DISTANT

    if distance >= simplified_distance:
        return Level.SIMPLIFIED

    return Level.FULL


func get_nearest_distance(
    bounds: AABB,
    positions: Array[Vector3]
) -> float:
    var nearest: float = INF

    if not bounds.is_finite():
        return nearest

    if (
        bounds.size.x < 0.0
        or bounds.size.y < 0.0
        or bounds.size.z < 0.0
    ):
        return nearest

    for position in positions:
        if not position.is_finite():
            continue

        var closest := Vector3(
            clampf(position.x, bounds.position.x, bounds.end.x),
            clampf(position.y, bounds.position.y, bounds.end.y),
            clampf(position.z, bounds.position.z, bounds.end.z)
        )

        nearest = minf(
            nearest,
            position.distance_to(closest)
        )

    return nearest
