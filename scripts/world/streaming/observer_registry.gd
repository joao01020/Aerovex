extends RefCounted

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var _observers: Dictionary = {}


func register_observer(observer: StreamingObserver) -> bool:
    if observer == null or not observer.is_valid():
        return false

    var identifier := observer.get_identifier()

    if _observers.has(identifier):
        return false

    _observers[identifier] = observer

    return true


func unregister_observer(identifier: StringName) -> bool:
    return _observers.erase(identifier)


func get_observer(identifier: StringName) -> StreamingObserver:
    return _observers.get(identifier) as StreamingObserver


func has_observer(identifier: StringName) -> bool:
    return _observers.has(identifier)


func get_observer_count() -> int:
    return _observers.size()


func get_chunk_requirements(
    config: ChunkConfig
) -> Dictionary:
    var requirements: Dictionary = {}

    if config == null or not config.is_valid():
        return requirements

    for observer in _observers.values():
        var coordinates: Array[Vector2i] = (
            observer.get_required_chunks(config)
        )

        for coordinate in coordinates:
            if not requirements.has(coordinate):
                requirements[coordinate] = []

            requirements[coordinate].append(
                observer.get_identifier()
            )

    return requirements


func get_required_chunks(
    config: ChunkConfig
) -> Array[Vector2i]:
    var coordinates: Array[Vector2i] = []
    var requirements := get_chunk_requirements(config)

    for coordinate in requirements.keys():
        coordinates.append(coordinate)

    return coordinates


func get_chunk_retention(
    config: ChunkConfig,
    margin: int = 1
) -> Dictionary:
    var retention: Dictionary = {}

    if config == null or not config.is_valid():
        return retention

    if margin < 0:
        return retention

    for observer in _observers.values():
        var coordinates: Array[Vector2i] = (
            observer.get_retained_chunks(config, margin)
        )

        for coordinate in coordinates:
            if not retention.has(coordinate):
                retention[coordinate] = []

            retention[coordinate].append(
                observer.get_identifier()
            )

    return retention
