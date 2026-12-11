extends RefCounted

signal storage_changed

const DEFAULT_CAPACITY: int = 16 * 1024 * 1024

var _capacity: int
var _files: Dictionary = {}


func _init(capacity: int = DEFAULT_CAPACITY) -> void:
    _capacity = maxi(capacity, 1)


func is_valid_filename(filename: String) -> bool:
    if filename.is_empty() or filename.length() > 128:
        return false

    if filename.begins_with("."):
        return false

    for character in filename:
        if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_. ":
            return false

    return filename == filename.strip_edges()


func get_capacity() -> int:
    return _capacity


func get_used_space() -> int:
    var total: int = 0

    for content in _files.values():
        total += str(content).to_utf8_buffer().size()

    return total


func get_available_space() -> int:
    return _capacity - get_used_space()


func has_file(filename: String) -> bool:
    return _files.has(filename)


func get_file_count() -> int:
    return _files.size()


func write_file(
    filename: String,
    content: String
) -> bool:
    if not is_valid_filename(filename):
        return false

    if has_file(filename):
        return false

    if content.is_empty():
        return false

    var size := content.to_utf8_buffer().size()

    if size > get_available_space():
        return false

    _files[filename] = content

    storage_changed.emit()

    return true


func read_file(filename: String) -> Dictionary:
    if not has_file(filename):
        return {
            "success": false,
            "error": "file_not_found"
        }

    var content: String = _files[filename]

    return {
        "success": true,
        "filename": filename,
        "content": content,
        "size": content.to_utf8_buffer().size()
    }


func remove_file(filename: String) -> bool:
    if not has_file(filename):
        return false

    _files.erase(filename)

    storage_changed.emit()

    return true


func get_files() -> Array[String]:
    var result: Array[String] = []

    for filename in _files.keys():
        result.append(str(filename))

    result.sort()

    return result


func clear() -> void:
    if _files.is_empty():
        return

    _files.clear()

    storage_changed.emit()


func get_information() -> Dictionary:
    return {
        "capacity": get_capacity(),
        "used_space": get_used_space(),
        "available_space": get_available_space(),
        "file_count": get_file_count(),
        "files": get_files()
    }
