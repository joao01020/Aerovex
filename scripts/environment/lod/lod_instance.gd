extends Node3D

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

signal level_changed(previous: int, current: int)

var config: LodConfig
var current_level: int = -1

var _scenes: Array[PackedScene] = []
var _active_model: Node3D


func configure(
    scenes: Array[PackedScene],
    lod_config: LodConfig
) -> bool:
    if lod_config == null or not lod_config.is_valid():
        return false

    if scenes.size() != lod_config.get_level_count():
        return false

    for scene in scenes:
        if scene == null:
            return false

    _scenes = scenes.duplicate()
    config = lod_config

    return true


func update_lod(camera_position: Vector3) -> bool:
    if config == null:
        return false

    var distance := global_position.distance_to(
        camera_position
    )

    var next_level := config.select_level(
        distance,
        current_level
    )

    return set_level(next_level)


func set_level(level: int) -> bool:
    if level < 0 or level >= _scenes.size():
        return false

    if level == current_level:
        return false

    var model := _scenes[level].instantiate() as Node3D

    if model == null:
        push_error("Invalid LOD model")
        return false

    if is_instance_valid(_active_model):
        remove_child(_active_model)
        _active_model.queue_free()

    var previous := current_level

    _active_model = model
    add_child(_active_model)

    current_level = level

    level_changed.emit(previous, current_level)

    return true
