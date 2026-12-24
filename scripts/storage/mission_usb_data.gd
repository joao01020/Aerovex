extends RefCounted

const ITEM_ID: String = "mission_02_usb"
const DEVICE_ID: String = "usb-drive-001"

const FILENAME: String = "backup.enc"

const DOWNLOAD_PATH: String = (
    "/home/player/Downloads/" + FILENAME
)

const CAPACITY_BYTES: int = 8000000000

const PROTECTED_CONTENT: String = (
    "[Arquivo criptografado]\n"
    + "Visualização indisponível."
)


static func get_file_information() -> Dictionary:
    return {
        "filename": FILENAME,
        "protected": true,
        "readable": false
    }
