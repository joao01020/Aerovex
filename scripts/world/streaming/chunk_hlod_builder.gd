extends RefCounted

const HLODConfig = preload(
    "res://scripts/world/streaming/chunk_hlod_config.gd"
)

var minimum_detail_size: float = 0.20
var minimum_distant_size: float = 0.40

var _glass_material: StandardMaterial3D


func _init() -> void:
    _glass_material = StandardMaterial3D.new()
    _glass_material.albedo_color = Color.WHITE
    _glass_material.vertex_color_use_as_albedo = true
    _glass_material.metallic = 0.0
    _glass_material.roughness = 0.85


func is_valid() -> bool:
    return (
        is_finite(minimum_detail_size)
        and is_finite(minimum_distant_size)
        and minimum_detail_size > 0.0
        and minimum_distant_size >= minimum_detail_size
    )


func should_keep(
    batch_name: String,
    bounds: AABB,
    level: int
) -> bool:
    if not is_valid():
        return true

    if not bounds.is_finite():
        return true

    if level == HLODConfig.Level.FULL:
        return true

    if level not in [
        HLODConfig.Level.SIMPLIFIED,
        HLODConfig.Level.DISTANT
    ]:
        return true

    if batch_name.begins_with("CityWindowsBatch"):
        return level == HLODConfig.Level.SIMPLIFIED

    if batch_name.begins_with("ReflectiveGlassBatch"):
        return level == HLODConfig.Level.SIMPLIFIED

    if not batch_name.begins_with("CityGeometryBatch"):
        return true

    var size := bounds.size

    if level == HLODConfig.Level.SIMPLIFIED:
        # Preserve building volumes and broad facade panels.
        var large_axes: int = 0

        for dimension in [size.x, size.y, size.z]:
            if dimension >= minimum_detail_size:
                large_axes += 1

        return large_axes >= 2

    # Preserve substantial volumes and roof silhouettes.
    return (
        size.x >= minimum_distant_size
        and size.y >= minimum_distant_size
        and size.z >= minimum_distant_size
    )


func build_batch(
    source: MultiMeshInstance3D,
    level: int
) -> MultiMeshInstance3D:
    if not is_valid():
        return null

    if not is_instance_valid(source):
        return null

    if source.multimesh == null:
        return null

    if source.multimesh.mesh == null:
        return null

    if source.get_meta("global_batch", false):
        return null

    if level not in [
        HLODConfig.Level.SIMPLIFIED,
        HLODConfig.Level.DISTANT
    ]:
        return null

    var original := source.multimesh

    if original.transform_format != MultiMesh.TRANSFORM_3D:
        return null

    var source_transforms: Array = source.get_meta(
        "source_transforms", []
    )

    var source_colors: Array = source.get_meta(
        "source_colors", []
    )

    var has_source_transforms := (
        source_transforms.size() == original.instance_count
    )

    var has_source_colors := (
        source_colors.size() == original.instance_count
    )

    var indices: Array[int] = []

    var mesh_bounds := original.mesh.get_aabb()
    var instance_limit := original.instance_count

    if original.visible_instance_count >= 0:
        instance_limit = mini(
            instance_limit,
            original.visible_instance_count
        )

    for index in range(instance_limit):
        var instance_transform: Transform3D

        if has_source_transforms:
            instance_transform = source_transforms[index]
        else:
            instance_transform = original.get_instance_transform(index)

        var bounds: AABB = (
            instance_transform * mesh_bounds
        )

        if should_keep(String(source.name), bounds, level):
            indices.append(index)

    if indices.is_empty():
        return null

    var reduced := MultiMesh.new()

    reduced.transform_format = MultiMesh.TRANSFORM_3D
    reduced.use_colors = original.use_colors
    reduced.use_custom_data = original.use_custom_data
    reduced.mesh = original.mesh
    reduced.instance_count = indices.size()

    var reduced_transforms: Array[Transform3D] = []
    var reduced_colors: Array[Color] = []

    for index in range(indices.size()):
        var original_index := indices[index]

        var transform_value: Transform3D

        if has_source_transforms:
            transform_value = source_transforms[original_index]
        else:
            transform_value = original.get_instance_transform(
                original_index
            )

        reduced_transforms.append(transform_value)

        reduced.set_instance_transform(
            index,
            transform_value
        )

        if original.use_colors:
            var color_value: Color

            if has_source_colors:
                color_value = source_colors[original_index]
            else:
                color_value = original.get_instance_color(original_index)

            reduced_colors.append(color_value)
            reduced.set_instance_color(index, color_value)

        if original.use_custom_data:
            reduced.set_instance_custom_data(
                index,
                original.get_instance_custom_data(original_index)
            )

    var visual := MultiMeshInstance3D.new()

    visual.name = "%s_HLOD%d" % [
        source.name,
        level
    ]

    visual.multimesh = reduced
    visual.transform = source.transform
    visual.material_override = source.material_override
    visual.cast_shadow = source.cast_shadow
    visual.layers = source.layers

    if String(source.name).begins_with("ReflectiveGlassBatch"):
        visual.material_override = _glass_material

    if source.has_meta("chunk_coordinate"):
        visual.set_meta(
            "chunk_coordinate",
            source.get_meta("chunk_coordinate")
        )

    visual.set_meta("source_transforms", reduced_transforms)
    visual.set_meta("source_colors", reduced_colors)
    visual.set_meta("hlod_level", level)
    visual.hide()

    return visual
