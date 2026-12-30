extends RefCounted

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)


func partition(
    transforms: Array[Transform3D],
    config: ChunkConfig
) -> Dictionary:
    var groups: Dictionary = {}

    if config == null or not config.is_valid():
        return groups

    for index in range(transforms.size()):
        var coordinate := config.position_to_chunk(
            transforms[index].origin
        )

        if not groups.has(coordinate):
            groups[coordinate] = []

        groups[coordinate].append(index)

    return groups


func create_batches(
    parent: Node3D,
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array[Color],
    config: ChunkConfig
) -> int:
    if parent == null or mesh == null:
        return 0

    if config == null or not config.is_valid():
        return 0

    if not colors.is_empty():
        if colors.size() != transforms.size():
            push_error("Spatial batch color count mismatch.")
            return 0

    var groups := partition(transforms, config)
    var use_colors := not colors.is_empty()
    var total_instances: int = 0

    for key in groups:
        var coordinate: Vector2i = key
        var indices: Array = groups[key]

        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = use_colors
        batch.mesh = mesh
        batch.instance_count = indices.size()

        var source_transforms: Array[Transform3D] = []
        var source_colors: Array[Color] = []

        var center := config.chunk_to_center(coordinate)

        for local_index in range(indices.size()):
            var source_index: int = indices[local_index]

            var local_transform := transforms[source_index]
            local_transform.origin -= center
            source_transforms.append(local_transform)

            if use_colors:
                source_colors.append(colors[source_index])

            batch.set_instance_transform(
                local_index,
                local_transform
            )

            if use_colors:
                batch.set_instance_color(
                    local_index,
                    colors[source_index]
                )

        var visual := MultiMeshInstance3D.new()

        visual.name = "%s_%d_%d" % [
            batch_name,
            coordinate.x,
            coordinate.y
        ]

        visual.multimesh = batch
        visual.position = center

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        visual.set_meta("chunk_coordinate", coordinate)
        visual.set_meta("source_transforms", source_transforms)
        visual.set_meta("source_colors", source_colors)

        parent.add_child(visual)

        total_instances += indices.size()

    print(
        "[SpatialBatch] ",
        batch_name,
        " | Chunks: ",
        groups.size(),
        " | Instances: ",
        total_instances
    )

    return total_instances


func is_oversized(
    mesh: Mesh,
    transform_value: Transform3D,
    config: ChunkConfig
) -> bool:
    var bounds: AABB = transform_value * mesh.get_aabb()

    return (
        bounds.size.x > config.chunk_size
        or bounds.size.z > config.chunk_size
    )


func create_global_batch(
    parent: Node3D,
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> int:
    if transforms.is_empty():
        return 0

    if parent == null or mesh == null:
        return 0

    if not colors.is_empty() and colors.size() != transforms.size():
        push_error("Global batch color count mismatch.")
        return 0

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = not colors.is_empty()
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for index in range(transforms.size()):
        batch.set_instance_transform(index, transforms[index])

        if batch.use_colors:
            batch.set_instance_color(index, colors[index])

    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    visual.set_meta("global_batch", true)
    if batch_name.begins_with("ResidentialWindow"):
        visual.set_meta("source_transforms", transforms.duplicate())
        visual.set_meta("source_colors", colors.duplicate())
    parent.add_child(visual)

    return transforms.size()


func create_world_batches(
    parent: Node3D,
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array[Color],
    config: ChunkConfig
) -> int:
    if parent == null or mesh == null:
        return 0

    if config == null or not config.is_valid():
        return 0

    if not colors.is_empty() and colors.size() != transforms.size():
        push_error("World batch color count mismatch.")
        return 0

    var regional_transforms: Array[Transform3D] = []
    var regional_colors: Array[Color] = []

    var global_transforms: Array[Transform3D] = []
    var global_colors: Array[Color] = []

    for index in range(transforms.size()):
        var transform_value := transforms[index]

        if is_oversized(mesh, transform_value, config):
            global_transforms.append(transform_value)

            if not colors.is_empty():
                global_colors.append(colors[index])
        else:
            regional_transforms.append(transform_value)

            if not colors.is_empty():
                regional_colors.append(colors[index])

    var regional_count := create_batches(
        parent,
        batch_name,
        mesh,
        regional_transforms,
        regional_colors,
        config
    )

    var global_count := create_global_batch(
        parent,
        batch_name + "_Global",
        mesh,
        global_transforms,
        global_colors
    )

    print(
        "[WorldBatch] ",
        batch_name,
        " | Regional: ",
        regional_count,
        " | Global: ",
        global_count
    )

    return regional_count + global_count
