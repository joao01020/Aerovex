extends RefCounted

const Schema = preload(
    "res://scripts/core/persistence/save_schema.gd"
)

const MAX_DEPTH := 32


static func validate(data: Variant) -> bool:
    if not data is Dictionary:
        return false

    if not is_supported(data):
        return false

    if data.get("format") != Schema.FORMAT:
        return false

    if not data.get("schema_version") is int:
        return false

    if data["schema_version"] != Schema.SCHEMA_VERSION:
        return false

    for key in ["game_version", "codename"]:
        if not data.get(key) is String:
            return false

        if data[key].strip_edges().is_empty():
            return false

    if not data.get("saved_at") is int:
        return false

    if data["saved_at"] <= 0:
        return false

    var systems: Variant = data.get("systems")

    if not systems is Dictionary:
        return false

    for key in systems:
        if key.strip_edges().is_empty():
            return false

        if not systems[key] is Dictionary:
            return false

    return true


static func is_supported(
    value: Variant,
    depth: int = 0
) -> bool:
    if depth > MAX_DEPTH:
        return false

    match typeof(value):
        TYPE_NIL, TYPE_BOOL, TYPE_STRING, TYPE_INT:
            return true

        TYPE_FLOAT:
            return is_finite(value)

        TYPE_ARRAY:
            for item in value:
                if not is_supported(item, depth + 1):
                    return false

            return true

        TYPE_DICTIONARY:
            for key in value:
                if not key is String:
                    return false

                if not is_supported(value[key], depth + 1):
                    return false

            return true

    return false
