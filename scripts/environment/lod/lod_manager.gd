extends Node

const LodInstance = preload(
    "res://scripts/environment/lod/lod_instance.gd"
)

@export var update_interval: float = 0.2

var enabled: bool = true

var _instances: Array[LodInstance] = []
var _elapsed: float = 0.0
var _transitions: int = 0


func register_instance(instance: LodInstance) -> void:
    if not is_instance_valid(instance):
        return

    if _instances.has(instance):
        return

    _instances.append(instance)


func unregister_instance(instance: LodInstance) -> void:
    _instances.erase(instance)


func clear_instances() -> void:
    _instances.clear()
    _transitions = 0


func _process(delta: float) -> void:
    if not enabled:
        return

    _elapsed += delta

    if _elapsed < update_interval:
        return

    _elapsed = 0.0

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    update_instances(camera.global_position)


func update_instances(camera_position: Vector3) -> void:
    for index in range(_instances.size() - 1, -1, -1):
        var instance := _instances[index]

        if not is_instance_valid(instance):
            _instances.remove_at(index)
            continue

        if instance.update_lod(camera_position):
            _transitions += 1


func get_distribution() -> Dictionary:
    var distribution: Dictionary = {}

    for instance in _instances:
        if not is_instance_valid(instance):
            continue

        var level := instance.current_level

        distribution[level] = (
            int(distribution.get(level, 0)) + 1
        )

    return distribution


func get_transition_count() -> int:
    return _transitions


func reset_transition_count() -> void:
    _transitions = 0
