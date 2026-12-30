extends RefCounted

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var _identifier: StringName

var position: Vector3 = Vector3.ZERO
var radius: int = 1
var enabled: bool = true


func _init(identifier: StringName = &"") -> void:
    _identifier = identifier


func get_identifier() -> StringName:
    return _identifier


func is_valid() -> bool:
    return (
        _identifier != &""
        and radius >= 0
        and position.is_finite()
    )


func get_required_chunks(
    config: ChunkConfig
) -> Array[Vector2i]:
    var coordinates: Array[Vector2i] = []

    if not enabled or not is_valid():
        return coordinates

    if config == null or not config.is_valid():
        return coordinates

    var center := config.position_to_chunk(position)

    for x in range(-radius, radius + 1):
        for z in range(-radius, radius + 1):
            coordinates.append(
                center + Vector2i(x, z)
            )

    return coordinates


func get_retained_chunks(
    config: ChunkConfig,
    margin: int = 1
) -> Array[Vector2i]:
    var coordinates: Array[Vector2i] = []

    if not enabled or not is_valid():
        return coordinates

    if config == null or not config.is_valid():
        return coordinates

    if margin < 0:
        return coordinates

    var center := config.position_to_chunk(position)
    var retention_radius := radius + margin

    for x in range(-retention_radius, retention_radius + 1):
        for z in range(-retention_radius, retention_radius + 1):
            coordinates.append(
                center + Vector2i(x, z)
            )

    return coordinates
