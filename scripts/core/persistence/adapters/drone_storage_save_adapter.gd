extends RefCounted
## Persist the existing virtual file store, independently of aircraft physics.

const Storage = preload("res://scripts/storage/drone_storage.gd")

var storage: Storage


func _init(device_storage: Storage) -> void:
    storage = device_storage


func export_save_state() -> Dictionary:
    if not is_instance_valid(storage):
        return {}

    var files: Dictionary = {}
    for filename in storage.get_files():
        files[filename] = storage.read_file(filename)["content"]

    return {"capacity": storage.get_capacity(), "files": files}


func validate_save_state(data: Dictionary) -> bool:
    if not is_instance_valid(storage) or data.size() != 2:
        return false
    if not data.get("capacity") is int or data["capacity"] != storage.get_capacity():
        return false
    if not data.get("files") is Dictionary:
        return false

    var used := 0
    for filename in data["files"]:
        if not filename is String or not storage.is_valid_filename(filename):
            return false
        var content: Variant = data["files"][filename]
        if not content is String or content.is_empty():
            return false
        var size: int = content.to_utf8_buffer().size()
        if size > storage.get_capacity() - used:
            return false
        used += size

    return true


func restore_save_state(data: Dictionary) -> bool:
    if not validate_save_state(data):
        return false
    # Keep the storage object and its existing connections. Do not emit
    # file-transfer events as loading may still need to be rolled back.
    storage._files.clear()
    storage._files.merge(data["files"])
    return true
