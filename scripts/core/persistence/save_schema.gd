extends RefCounted

const FORMAT := "aerovex-save"
const SCHEMA_VERSION := 1
const GAME_VERSION := "0.1.0"
const CODENAME := "GENESIS"


static func create_snapshot(
    systems: Dictionary
) -> Dictionary:
    return {
        "format": FORMAT,
        "schema_version": SCHEMA_VERSION,
        "game_version": GAME_VERSION,
        "codename": CODENAME,
        "saved_at": int(Time.get_unix_time_from_system()),
        "systems": systems.duplicate(true)
    }
