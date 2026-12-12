extends RefCounted

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)


func create_plan(
    registry: ChunkRegistry,
    observers: ObserverRegistry,
    config: ChunkConfig,
    include_unloading: bool = false,
    retention_margin: int = 0,
    allow_unobserved_unloading: bool = false,
    predicted_chunks: Dictionary = {}
) -> Dictionary:
    var load_chunks: Array[Vector2i] = []
    var preload_chunks: Array[Vector2i] = []
    var activate_chunks: Array[Vector2i] = []
    var keep_chunks: Array[Vector2i] = []
    var pending_chunks: Array[Vector2i] = []
    var deactivate_chunks: Array[Vector2i] = []
    var unload_chunks: Array[Vector2i] = []

    var plan := {
        "load": load_chunks,
        "preload": preload_chunks,
        "activate": activate_chunks,
        "keep": keep_chunks,
        "pending": pending_chunks,
        "deactivate": deactivate_chunks,
        "unload": unload_chunks
    }

    if registry == null or observers == null:
        return plan

    if config == null or not config.is_valid():
        return plan

    var requirements := observers.get_chunk_requirements(config)

    var unloading_allowed: bool = (
        include_unloading
        and retention_margin >= 0
        and (
            not requirements.is_empty()
            or allow_unobserved_unloading
        )
    )

    var retention: Dictionary = {}

    if include_unloading and retention_margin > 0:
        retention = observers.get_chunk_retention(
            config,
            retention_margin
        )

    for record in registry.get_chunks():
        var coordinate := record.get_coordinate()

        var required: bool = (
            requirements.has(coordinate)
            or record.is_pinned()
        )

        if not required:
            if predicted_chunks.has(coordinate):
                match record.get_state():
                    ChunkState.State.UNLOADED:
                        preload_chunks.append(coordinate)

                    ChunkState.State.ACTIVE:
                        keep_chunks.append(coordinate)

                continue

            if retention.has(coordinate):
                if record.get_state() == ChunkState.State.ACTIVE:
                    keep_chunks.append(coordinate)

                continue

            if unloading_allowed:
                match record.get_state():
                    ChunkState.State.ACTIVE:
                        deactivate_chunks.append(coordinate)

                    ChunkState.State.LOADED:
                        unload_chunks.append(coordinate)

            continue

        match record.get_state():
            ChunkState.State.UNLOADED:
                load_chunks.append(coordinate)

            ChunkState.State.LOADING:
                pending_chunks.append(coordinate)

            ChunkState.State.LOADED:
                activate_chunks.append(coordinate)

            ChunkState.State.ACTIVE:
                keep_chunks.append(coordinate)

            ChunkState.State.UNLOADING:
                pending_chunks.append(coordinate)

    return plan
