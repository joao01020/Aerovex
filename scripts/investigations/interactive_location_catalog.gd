extends RefCounted
## Shared, static catalog for minimap and physical markers.
const DATA_PATH := "res://data/investigations/interactive_locations.json"

static func _position(value: Variant) -> Variant:
    if not value is Array or value.size() != 3:
        return null
    for component in value:
        if not (component is int or component is float):
            return null
    var point := Vector3(float(value[0]), float(value[1]), float(value[2]))
    return point if point.is_finite() else null

static func load_locations() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if not FileAccess.file_exists(DATA_PATH):
        return result
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
    if not raw is Dictionary or raw.get("version") != 1 or not raw.get("locations") is Array:
        push_warning("[InteractiveLocations] Invalid catalog.")
        return result
    var ids: Dictionary = {}
    for item in raw["locations"]:
        if not item is Dictionary or not item.get("enabled", false):
            continue
        var id: String = str(item.get("id", ""))
        var map_position: Variant = _position(item.get("map_position"))
        var marker_position: Variant = _position(item.get("marker_position"))
        if id.is_empty() or ids.has(id) or map_position == null or marker_position == null:
            continue
        ids[id] = true
        var raw_radius: Variant = item.get("interaction_radius", 2.0)
        var radius := 2.0
        if raw_radius is float or raw_radius is int:
            radius = clampf(float(raw_radius), 0.5, 5.0)
        result.append({"id": id, "map_position": map_position, "marker_position": marker_position, "interaction_radius": radius})
    return result
