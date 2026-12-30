extends Resource

@export var chunk_size: float = 36.0


func is_valid() -> bool:
    return is_finite(chunk_size) and chunk_size > 0.0


func position_to_chunk(position: Vector3) -> Vector2i:
    assert(is_valid(), "Invalid chunk configuration.")

    return Vector2i(
        floori((position.x + chunk_size * 0.5) / chunk_size),
        floori((position.z + chunk_size * 0.5) / chunk_size)
    )


func chunk_to_center(chunk: Vector2i) -> Vector3:
    assert(is_valid(), "Invalid chunk configuration.")

    return Vector3(
        float(chunk.x) * chunk_size,
        0.0,
        float(chunk.y) * chunk_size
    )


func chunk_distance(
    first: Vector2i,
    second: Vector2i
) -> int:
    return maxi(
        absi(first.x - second.x),
        absi(first.y - second.y)
    )
