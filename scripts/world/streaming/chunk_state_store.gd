extends RefCounted

var _regions: Dictionary = {}


func _is_valid_value(value: Variant, depth: int = 0) -> bool:
    if depth > 32:
        return false

    match typeof(value):
        TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME:
            return true

        TYPE_FLOAT:
            return is_finite(value)

        TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4:
            return value.is_finite()

        TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_VECTOR4I:
            return true

        TYPE_ARRAY:
            for item in value:
                if not _is_valid_value(item, depth + 1):
                    return false

            return true

        TYPE_DICTIONARY:
            for key in value:
                if not (key is String or key is StringName):
                    return false

                if not _is_valid_value(value[key], depth + 1):
                    return false

            return true

    return false


func save_entity(
    coordinate: Vector2i,
    identifier: StringName,
    state: Dictionary
) -> bool:
    if String(identifier).strip_edges().is_empty():
        return false

    if not _is_valid_value(state):
        return false

    if not _regions.has(coordinate):
        _regions[coordinate] = {}

    _regions[coordinate][identifier] = state.duplicate(true)

    return true


func has_entity(
    coordinate: Vector2i,
    identifier: StringName
) -> bool:
    if not _regions.has(coordinate):
        return false

    return _regions[coordinate].has(identifier)


func get_entity(
    coordinate: Vector2i,
    identifier: StringName
) -> Dictionary:
    if not has_entity(coordinate, identifier):
        return {}

    var state: Dictionary = _regions[coordinate][identifier]

    return state.duplicate(true)


func get_region(coordinate: Vector2i) -> Dictionary:
    if not _regions.has(coordinate):
        return {}

    var region: Dictionary = _regions[coordinate]

    return region.duplicate(true)


func erase_entity(
    coordinate: Vector2i,
    identifier: StringName
) -> bool:
    if not has_entity(coordinate, identifier):
        return false

    _regions[coordinate].erase(identifier)

    if _regions[coordinate].is_empty():
        _regions.erase(coordinate)

    return true


func erase_region(coordinate: Vector2i) -> bool:
    return _regions.erase(coordinate)


func get_region_count() -> int:
    return _regions.size()


func get_entity_count(coordinate: Vector2i) -> int:
    if not _regions.has(coordinate):
        return 0

    return _regions[coordinate].size()


func clear() -> void:
    _regions.clear()
