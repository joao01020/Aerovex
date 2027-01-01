extends RefCounted

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const Codec = preload(
    "res://scripts/core/persistence/save_codec.gd"
)

const MAX_SAVE_BYTES := 16777216

var directory: String
var last_error := ""


func _init(path: String = "user://saves") -> void:
    directory = ProjectSettings.globalize_path(path)


func get_primary_path() -> String:
    return directory.path_join("savegame.json")


func get_backup_path() -> String:
    return directory.path_join("savegame.bak")


func get_temporary_path() -> String:
    return directory.path_join("savegame.tmp")


func read_snapshot(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}

    var file := FileAccess.open(path, FileAccess.READ)

    if file == null:
        return {}

    if file.get_length() > MAX_SAVE_BYTES:
        file.close()
        return {}

    var content := file.get_as_text()
    file.close()

    var parser := JSON.new()

    if parser.parse(content) != OK:
        return {}

    var decoded := Codec.decode(parser.data)

    if not decoded["ok"]:
        return {}

    if not Validator.validate(decoded["value"]):
        return {}

    return decoded["value"]


func has_valid_save() -> bool:
    return (
        not read_snapshot(get_primary_path()).is_empty()
        or not read_snapshot(get_backup_path()).is_empty()
    )


func load_snapshot() -> Dictionary:
    last_error = ""

    var primary := read_snapshot(get_primary_path())

    if not primary.is_empty():
        return primary

    var backup := read_snapshot(get_backup_path())

    if not backup.is_empty():
        return backup

    last_error = "No valid save available"
    return {}


func fail(reason: String) -> bool:
    last_error = reason
    return false


func write_snapshot(data: Dictionary) -> bool:
    last_error = ""

    if not Validator.validate(data):
        return fail("Invalid snapshot")

    var encoded := Codec.encode(data)

    if not encoded["ok"]:
        return fail("Encoding failed")

    var content := JSON.stringify(
        encoded["value"], "", true, true
    )

    if content.to_utf8_buffer().size() > MAX_SAVE_BYTES:
        return fail("Save exceeds size limit")

    if DirAccess.make_dir_recursive_absolute(directory) != OK:
        return fail("Unable to create save directory")

    var primary := get_primary_path()
    var backup := get_backup_path()
    var temporary := get_temporary_path()

    var file := FileAccess.open(
        temporary, FileAccess.WRITE
    )

    if file == null:
        return fail("Unable to open temporary save")

    file.store_string(content)
    file.flush()

    var write_error := file.get_error()
    file.close()

    if write_error != OK:
        return fail("Temporary write failed")

    if read_snapshot(temporary) != data:
        return fail("Temporary verification failed")

    var previous := read_snapshot(primary)

    # Never replace a valid backup with a corrupt primary.
    if not previous.is_empty():
        var backup_temp := backup + ".tmp"

        if DirAccess.copy_absolute(primary, backup_temp) != OK:
            return fail("Backup creation failed")

        if read_snapshot(backup_temp) != previous:
            return fail("Backup verification failed")

        if DirAccess.rename_absolute(backup_temp, backup) != OK:
            return fail("Backup replacement failed")

    if DirAccess.rename_absolute(temporary, primary) != OK:
        return fail("Primary replacement failed")

    return true
