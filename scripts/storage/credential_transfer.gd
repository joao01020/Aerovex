extends RefCounted

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

const CaptureOperation = preload(
    "res://scripts/hacking/capture_operation.gd"
)

const VirtualFilesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

const DOWNLOAD_DIRECTORY := "/home/player/Downloads"

signal file_transferred(path: String)


func transfer(
    storage: DroneStorage,
    operation: CaptureOperation,
    filesystem: VirtualFilesystem,
    drone_recovered: bool,
    usb_connected: bool
) -> Dictionary:
    if not drone_recovered:
        return failure("drone_not_recovered")

    if not usb_connected:
        return failure("usb_not_connected")

    if storage == null or operation == null:
        return failure("storage_unavailable")

    if filesystem == null:
        return failure("filesystem_unavailable")

    if not operation.has_capture():
        return failure("capture_unavailable")

    var filename := operation.get_filename()

    if not storage.has_file(filename):
        return failure("file_not_found")

    var file := storage.read_file(filename)

    if not file.get("success", false):
        return failure("read_failed")

    var content: String = file["content"]

    if not operation.validate_capture(content):
        return failure("invalid_credential")

    if not filesystem.is_directory(DOWNLOAD_DIRECTORY):
        return failure("directory_not_found")

    var destination := DOWNLOAD_DIRECTORY.path_join(filename)

    if filesystem.exists(destination):
        return failure("file_already_exists")

    if not filesystem.write_file(destination, content):
        return failure("write_failed")

    file_transferred.emit(destination)

    return {
        "success": true,
        "filename": filename,
        "path": destination,
        "size": content.to_utf8_buffer().size()
    }


func failure(reason: String) -> Dictionary:
    return {
        "success": false,
        "error": reason
    }
