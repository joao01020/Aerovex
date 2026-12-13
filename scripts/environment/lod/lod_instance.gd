extends Node3D

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

signal level_changed(previous: int, current: int)

var config: LodConfig
var current_level: int = -1

var _models: Array[Node3D] = []
var _active_model: Node3D


func configure(
    scenes: Array[PackedScene],
    lod_config: LodConfig
) -> bool:
    if config != null:
        return false

    if lod_config == null or not lod_config.is_valid():
        return false

    if scenes.size() != lod_config.get_level_count():
        return false

    for scene in scenes:
        if scene == null:
            return false

    var prepared: Array[Node3D] = []

    for scene in scenes:
        var node := scene.instantiate()

        if not node is Node3D:
            if node != null:
                node.free()

            for model in prepared:
                model.free()

            return false

        var model := node as Node3D
        model.hide()
        prepared.append(model)

    config = lod_config
    _models = prepared

    for model in _models:
        add_child(model)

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
    if level < 0 or level >= _models.size():
        return false

    if level == current_level:
        return false

    var model := _models[level]

    if not is_instance_valid(model):
        return false

    if is_instance_valid(_active_model):
        _active_model.hide()

    var previous := current_level

    _active_model = model
    _active_model.show()

    current_level = level

    level_changed.emit(previous, current_level)

    return true
