extends "res://scripts/network/virtual_device.gd"

signal storage_changed
signal fault_changed(fault: bool)

var network_id: String
var protected_access: bool = true
var fault: bool = false

var _files: Dictionary = {}


func _init(
    id: String = "",
    title: String = "",
    location: Vector3 = Vector3.ZERO,
    router_id: String = ""
) -> void:
    super(
        id,
        title,
        DeviceType.SERVER,
        location,
        10.0
    )

    network_id = router_id.strip_edges()


func is_valid() -> bool:
    return (
        super.is_valid()
        and not network_id.is_empty()
        and network_id != device_id
    )


func is_operational() -> bool:
    return super.is_operational() and not fault


func set_fault(enabled: bool) -> void:
    if fault == enabled:
        return

    fault = enabled
    fault_changed.emit(fault)


func is_connected_to(router_id: String) -> bool:
    return (
        not network_id.is_empty()
        and network_id == router_id.strip_edges()
    )


func requires_authentication() -> bool:
    return protected_access


func is_valid_filename(filename: String) -> bool:
    return (
        not filename.is_empty()
        and filename == filename.strip_edges()
        and filename != "."
        and filename != ".."
        and not filename.contains("/")
        and not filename.contains("\\")
        and not filename.contains(":")
        and not filename.contains("\n")
        and not filename.contains("\r")
        and not filename.contains("\t")
        and not has_control_characters(filename)
    )


func has_control_characters(value: String) -> bool:
    for index in range(value.length()):
        var codepoint := value.unicode_at(index)

        if codepoint < 32 or codepoint == 127:
            return true

    return false


func add_file(
    filename: String,
    content: String
) -> bool:
    if not is_valid_filename(filename):
        return false

    if _files.has(filename):
        return false

    _files[filename] = content

    storage_changed.emit()

    return true


func has_file(filename: String) -> bool:
    return _files.has(filename)


func get_file_count() -> int:
    return _files.size()


func get_file_size(filename: String) -> int:
    if not has_file(filename):
        return -1

    var content: String = _files[filename]

    return content.to_utf8_buffer().size()


func get_file_list() -> Array[String]:
    var filenames: Array[String] = []

    for filename in _files:
        filenames.append(filename)

    filenames.sort()

    return filenames


func read_file(filename: String) -> Dictionary:
    if not is_operational():
        return {
            "success": false,
            "error": "server_unavailable"
        }

    if not has_file(filename):
        return {
            "success": false,
            "error": "file_not_found"
        }

    return {
        "success": true,
        "filename": filename,
        "content": _files[filename],
        "size": get_file_size(filename)
    }


func remove_file(filename: String) -> bool:
    if not has_file(filename):
        return false

    _files.erase(filename)

    storage_changed.emit()

    return true


func get_storage_size() -> int:
    var total: int = 0

    for filename in _files:
        total += get_file_size(filename)

    return total


func get_information() -> Dictionary:
    var information := super.get_information()

    information["network_id"] = network_id
    information["protected"] = protected_access
    information["fault"] = fault
    information["file_count"] = get_file_count()
    information["storage_size"] = get_storage_size()

    return information
