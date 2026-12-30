extends RefCounted

var _originals: Dictionary = {}
var _active_instances: Dictionary = {}
var _initialized: bool = false


func initialize(source: Node3D) -> bool:
    if _initialized:
        return false

    if not is_instance_valid(source):
        return false

    for child in source.get_children():
        if not child is MultiMeshInstance3D:
            continue

        if child.get_meta("global_batch", false):
            continue

        if not child.has_meta("chunk_coordinate"):
            continue

        var coordinate = child.get_meta("chunk_coordinate")

        if not coordinate is Vector2i:
            continue

        if child.multimesh == null:
            continue

        if not _originals.has(coordinate):
            _originals[coordinate] = []

        _originals[coordinate].append({
            "node": child,
            "visible": child.visible
        })

    if _originals.is_empty():
        return false

    _initialized = true

    return true


func activate_region(
    coordinate: Vector2i,
    instance: Node3D
) -> bool:
    if not _initialized:
        return false

    if not _originals.has(coordinate):
        return false

    if not is_instance_valid(instance):
        return false

    if not instance.is_inside_tree():
        return false

    if instance.is_queued_for_deletion():
        return false

    if instance.get_meta("chunk_coordinate", null) != coordinate:
        return false

    if _active_instances.has(coordinate):
        return false

    var originals: Array = _originals[coordinate]

    if instance.get_child_count() != originals.size():
        return false

    var streamed_visuals: Array[MultiMeshInstance3D] = []

    for index in range(originals.size()):
        var original = originals[index]["node"]

        if not is_instance_valid(original):
            return false

        if original.is_queued_for_deletion():
            return false

        var streamed := instance.get_child(index) as MultiMeshInstance3D

        if streamed == null:
            return false

        if streamed.is_queued_for_deletion():
            return false

        if streamed.multimesh != original.multimesh:
            return false

        if streamed.get_meta("chunk_coordinate", null) != coordinate:
            return false

        streamed_visuals.append(streamed)

    # Complete validation before changing visibility.
    for index in range(originals.size()):
        var original = originals[index]["node"]
        streamed_visuals[index].visible = originals[index]["visible"]
        original.hide()

    instance.show()

    _active_instances[coordinate] = instance

    return true


func restore_region(coordinate: Vector2i) -> bool:
    if not _active_instances.has(coordinate):
        return false

    var instance = _active_instances[coordinate]

    if is_instance_valid(instance):
        instance.hide()

    for entry in _originals[coordinate]:
        var original = entry["node"]

        if is_instance_valid(original):
            original.visible = entry["visible"]

    _active_instances.erase(coordinate)

    return true


func reconcile() -> int:
    var restored: int = 0

    for coordinate in _active_instances.keys():
        var instance = _active_instances[coordinate]

        if is_instance_valid(instance):
            if (
                instance.is_inside_tree()
                and not instance.is_queued_for_deletion()
            ):
                continue

        if restore_region(coordinate):
            restored += 1

    return restored


func restore_all() -> void:
    for coordinate in _active_instances.keys():
        restore_region(coordinate)


func get_registered_region_count() -> int:
    return _originals.size()


func get_active_region_count() -> int:
    return _active_instances.size()


func is_region_active(coordinate: Vector2i) -> bool:
    return _active_instances.has(coordinate)
