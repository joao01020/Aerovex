extends "res://scripts/electronics/virtual_device.gd"

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

const CAPACITY_BYTES: int = USBData.CAPACITY_BYTES


func _init() -> void:
    device_id = USBData.DEVICE_ID
    device_name = "Pendrive USB"
    device_type = "Mass Storage"
    manufacturer = "Desconhecido"
    firmware_version = ""
    baud_rate = 0


func get_information() -> Dictionary:
    var information := super.get_information()

    information["capacity_bytes"] = CAPACITY_BYTES
    information["storage_device"] = true

    return information


func get_files() -> Array[Dictionary]:
    if not connected:
        return []

    return [USBData.get_file_information()]
