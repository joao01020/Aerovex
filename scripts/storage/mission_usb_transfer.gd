extends RefCounted

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

signal file_transferred(path: String)


func transfer(
    filesystem,
    usb_recovered: bool,
    usb_connected: bool
) -> Dictionary:
    if not usb_recovered:
        return failure("usb_not_recovered")

    if not usb_connected:
        return failure("usb_not_connected")

    if filesystem == null:
        return failure("filesystem_unavailable")

    var destination: String = USBData.DOWNLOAD_PATH

    if filesystem.exists(destination):
        return failure("file_already_exists")

    if not filesystem.write_protected_file(
        destination,
        USBData.PROTECTED_CONTENT
    ):
        return failure("write_failed")

    file_transferred.emit(destination)

    return {
        "success": true,
        "filename": USBData.FILENAME,
        "path": destination
    }


func failure(reason: String) -> Dictionary:
    return {
        "success": false,
        "error": reason
    }
