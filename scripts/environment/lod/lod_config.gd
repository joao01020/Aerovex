extends Resource

@export var distances: PackedFloat32Array = PackedFloat32Array([
    20.0,
    50.0
])

@export var hysteresis: float = 5.0


func is_valid() -> bool:
    if hysteresis < 0.0:
        return false

    var previous := 0.0

    for distance in distances:
        if distance <= previous:
            return false

        if distance - previous <= hysteresis * 2.0:
            return false

        previous = distance

    return true


func get_level_count() -> int:
    return distances.size() + 1


func select_level(
    distance: float,
    current_level: int = -1
) -> int:
    distance = maxf(distance, 0.0)

    if current_level < 0 or current_level >= get_level_count():
        var level := 0

        for threshold in distances:
            if distance < threshold:
                break

            level += 1

        return level

    var level := current_level

    while level < distances.size():
        if distance < distances[level] + hysteresis:
            break

        level += 1

    while level > 0:
        if distance >= distances[level - 1] - hysteresis:
            break

        level -= 1

    return level
