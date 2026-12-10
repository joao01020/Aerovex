extends "res://scripts/electronics/virtual_device.gd"

const FLASH_SIZE: int = 4 * 1024 * 1024
const CPU_FREQUENCY: int = 240
const LOGIC_VOLTAGE: float = 3.3

var firmware: String = ""
var restart_count: int = 0


func _init(
    id: String = "esp32-001",
    label: String = "ESP32"
) -> void:
    device_id = id
    device_name = label
    device_type = "Microcontroller"
    manufacturer = "Espressif"
    firmware_version = "Factory"


func get_information() -> Dictionary:
    var information := super.get_information()

    information["chip"] = "ESP32"
    information["flash_bytes"] = FLASH_SIZE
    information["cpu_mhz"] = CPU_FREQUENCY
    information["logic_voltage"] = LOGIC_VOLTAGE
    information["restart_count"] = restart_count
    information["wifi"] = true
    information["bluetooth"] = true

    return information


func restart() -> bool:
    if not connected:
        return false

    restart_count += 1

    changed.emit()

    return true
