extends RefCounted

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var prediction_seconds: float = 2.0
var max_distance: float = 36.0
var min_speed: float = 0.5


func is_valid() -> bool:
    return (
        is_finite(prediction_seconds)
        and prediction_seconds > 0.0
        and is_finite(max_distance)
        and max_distance > 0.0
        and is_finite(min_speed)
        and min_speed >= 0.0
    )


func predict_position(
    position: Vector3,
    velocity: Vector3
) -> Vector3:
    if not position.is_finite():
        return position

    if not is_valid() or not velocity.is_finite():
        return position

    var horizontal := Vector3(
        velocity.x,
        0.0,
        velocity.z
    )

    var speed := horizontal.length()

    if not is_finite(speed):
        return position

    if speed <= 0.0 or speed < min_speed:
        return position

    var distance := minf(
        speed * prediction_seconds,
        max_distance
    )

    var predicted := (
        position
        + horizontal.normalized() * distance
    )

    if not predicted.is_finite():
        return position

    return predicted


func get_predicted_chunks(
    config: ChunkConfig,
    position: Vector3,
    velocity: Vector3,
    radius: int
) -> Array[Vector2i]:
    var result: Array[Vector2i] = []

    if config == null or not config.is_valid():
        return result

    if not is_valid() or radius < 0:
        return result

    if not position.is_finite():
        return result

    var predicted := predict_position(
        position,
        velocity
    )

    var current_chunk := config.position_to_chunk(
        position
    )

    var predicted_chunk := config.position_to_chunk(
        predicted
    )

    if current_chunk == predicted_chunk:
        return result

    for x in range(-radius, radius + 1):
        for z in range(-radius, radius + 1):
            var coordinate := (
                predicted_chunk + Vector2i(x, z)
            )

            if config.chunk_distance(
                coordinate,
                current_chunk
            ) <= radius:
                continue

            result.append(coordinate)

    return result
