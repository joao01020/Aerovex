extends RefCounted

const DICTIONARIES := {
    "basic.list": {
        "name": "Lista básica",
        "entries": 1000,
        "duration": 6.0
    }
}


static func has_dictionary(id: String) -> bool:
    return DICTIONARIES.has(id)


static func get_dictionary(id: String) -> Dictionary:
    if not has_dictionary(id):
        return {}

    return DICTIONARIES[id].duplicate(true)


static func get_ids() -> PackedStringArray:
    var ids := PackedStringArray()

    for id in DICTIONARIES:
        ids.append(id)

    ids.sort()

    return ids
