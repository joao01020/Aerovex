extends RefCounted

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)


func build_scenes(
    source: Node3D,
    config: ChunkConfig
) -> Dictionary:
    var scenes: Dictionary = {}

    if not is_instance_valid(source):
        return scenes

    if config == null or not config.is_valid():
        return scenes

    var groups: Dictionary = {}

    for child in source.get_children():
        if not child is MultiMeshInstance3D:
            continue

        if child.get_meta("global_batch", false):
            continue

        if not child.has_meta("chunk_coordinate"):
            continue

        var coordinate_value = child.get_meta(
            "chunk_coordinate"
        )

        if not coordinate_value is Vector2i:
            continue

        var coordinate: Vector2i = coordinate_value

        if child.multimesh == null:
            continue

        if not groups.has(coordinate):
            groups[coordinate] = []

        groups[coordinate].append(child)

    for coordinate in groups:
        var scene := _build_scene(
            coordinate,
            groups[coordinate],
            config
        )

        if scene == null:
            return {}

        scenes[coordinate] = scene

    return scenes


func _build_scene(
    coordinate: Vector2i,
    visuals: Array,
    config: ChunkConfig
) -> PackedScene:
    var chunk := Node3D.new()

    chunk.name = "Chunk_%d_%d" % [
        coordinate.x,
        coordinate.y
    ]

    chunk.set_meta("chunk_coordinate", coordinate)

    var center := config.chunk_to_center(coordinate)

    for source_visual in visuals:
        var visual := source_visual.duplicate(0) as MultiMeshInstance3D

        if visual == null:
            chunk.free()
            return null

        chunk.add_child(visual)

        visual.owner = chunk
        visual.position -= center

    var scene := PackedScene.new()
    var result := scene.pack(chunk)

    chunk.free()

    if result != OK:
        return null

    return scene
