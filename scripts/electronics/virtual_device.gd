extends RefCounted

signal changed

var device_id: String
var device_name: String
var device_type: String
var manufacturer: String

var connected: bool = false
var port: String = ""
var firmware_version: String = ""
var baud_rate: int = 115200


func connect_to_port(address: String) -> bool:
    if connected or address.is_empty():
        return false

    connected = true
    port = address

    changed.emit()

    return true


func disconnect_from_port() -> bool:
    if not connected:
        return false

    connected = false
    port = ""

    changed.emit()

    return true


func get_information() -> Dictionary:
    return {
        "id": device_id,
        "name": device_name,
        "type": device_type,
        "manufacturer": manufacturer,
        "connected": connected,
        "port": port,
        "firmware": firmware_version,
        "baud_rate": baud_rate
    }
