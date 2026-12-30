extends RefCounted

var _scenes: Dictionary = {}


func register_scene(
    coordinate: Vector2i,
    scene: PackedScene
) -> bool:
    if scene == null:
        return false

    if not scene.can_instantiate():
        return false

    if _scenes.has(coordinate):
        return false

    _scenes[coordinate] = scene

    return true


func unregister_scene(coordinate: Vector2i) -> bool:
    return _scenes.erase(coordinate)


func get_scene(coordinate: Vector2i) -> PackedScene:
    return _scenes.get(coordinate) as PackedScene


func has_scene(coordinate: Vector2i) -> bool:
    return _scenes.has(coordinate)


func get_scene_count() -> int:
    return _scenes.size()


func get_coordinates() -> Array[Vector2i]:
    var coordinates: Array[Vector2i] = []

    for coordinate in _scenes.keys():
        coordinates.append(coordinate)

    return coordinates
