extends RefCounted

const DEFAULT_RANGE: float = 18.0
const DEFAULT_FIELD_OF_VIEW: float = 70.0
const DEFAULT_MAX_ALTITUDE: float = 8.0

const MIN_DISTANCE: float = 0.001


static func get_altitude(position: Vector3) -> float:
    return maxf(0.0, position.y)


static func get_horizontal_distance(
    origin: Vector3,
    target: Vector3
) -> float:
    return Vector2(
        target.x - origin.x,
        target.z - origin.z
    ).length()


static func is_altitude_safe(
    target: Vector3,
    max_altitude: float
) -> bool:
    if not target.is_finite():
        return false

    if not is_finite(max_altitude):
        return false

    if max_altitude < 0.0:
        return false

    return get_altitude(target) > max_altitude


static func is_inside_detection_area(
    origin: Vector3,
    direction: Vector3,
    target: Vector3,
    detection_range: float = DEFAULT_RANGE,
    field_of_view: float = DEFAULT_FIELD_OF_VIEW,
    max_altitude: float = DEFAULT_MAX_ALTITUDE
) -> bool:
    if not origin.is_finite():
        return false

    if not direction.is_finite():
        return false

    if not target.is_finite():
        return false

    if not is_finite(detection_range):
        return false

    if not is_finite(field_of_view):
        return false

    if not is_finite(max_altitude):
        return false

    if detection_range <= 0.0:
        return false

    if field_of_view <= 0.0 or field_of_view >= 180.0:
        return false

    if max_altitude < 0.0:
        return false

    if is_altitude_safe(target, max_altitude):
        return false

    var horizontal_offset := Vector2(
        target.x - origin.x,
        target.z - origin.z
    )

    var distance := horizontal_offset.length()

    if distance <= MIN_DISTANCE:
        return false

    if distance > detection_range:
        return false

    var horizontal_direction := Vector2(
        direction.x,
        direction.z
    )

    if horizontal_direction.length() <= MIN_DISTANCE:
        return false

    var alignment := horizontal_direction.normalized().dot(
        horizontal_offset.normalized()
    )

    var minimum_alignment := cos(
        deg_to_rad(field_of_view * 0.5)
    )

    return (
        alignment >= minimum_alignment
        or is_equal_approx(alignment, minimum_alignment)
    )
