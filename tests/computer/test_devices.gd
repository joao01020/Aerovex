extends SceneTree

const Manager = preload(
    "res://scripts/computer/core/device_manager.gd"
)

const ESP32 = preload(
    "res://scripts/electronics/microcontrollers/esp32.gd"
)

var total: int = 0
var failures: int = 0


func check(condition: bool, description: String) -> void:
    total += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var manager = Manager.new()

    var drone = ESP32.new("drone-001", "ESP32 - Drone")
    var board = ESP32.new("board-001", "ESP32 - DevKit")

    check(manager.get_connected_devices().is_empty(), "Initial state")
    check(manager.register_device(drone), "Register drone")
    check(manager.register_device(board), "Register board")
    check(not manager.register_device(drone), "Reject duplicate")
    check(manager.get_registered_devices().size() == 2, "Registered devices")
    check(not manager.connect_device("missing"), "Reject unknown device")
    check(not drone.restart(), "Reject disconnected restart")

    check(manager.connect_device("drone-001"), "Connect drone")
    check(drone.connected, "Drone connection state")
    check(drone.port == "/dev/ttyUSB0", "First USB port")

    check(manager.connect_device("board-001"), "Connect board")
    check(board.port == "/dev/ttyUSB1", "Second USB port")
    check(drone.port != board.port, "Independent ports")
    check(not manager.connect_device("drone-001"), "Reject duplicate connection")
    check(manager.get_connected_devices().size() == 2, "Connected devices")
    check(manager.get_device_by_port("/dev/ttyUSB0") == drone, "Port lookup")

    check(drone.restart(), "Restart device")
    check(drone.restart_count == 1, "Restart counter")
    check(board.restart_count == 0, "Independent device state")
    check(drone.get_information()["chip"] == "ESP32", "Chip identification")
    check(drone.get_information()["flash_bytes"] == 4194304, "Flash capacity")

    check(not manager.unregister_device("drone-001"), "Protect connected device")
    check(manager.disconnect_device("drone-001"), "Disconnect drone")
    check(not drone.connected, "Disconnected state")
    check(drone.port.is_empty(), "Clear device port")
    check(manager.get_device_by_port("/dev/ttyUSB0") == null, "Release port")
    check(not manager.disconnect_device("drone-001"), "Reject duplicate disconnect")

    check(manager.connect_device("drone-001"), "Reconnect drone")
    check(drone.port == "/dev/ttyUSB0", "Reuse available port")
    check(manager.disconnect_device("drone-001"), "Disconnect before removal")
    check(manager.unregister_device("drone-001"), "Remove device")
    check(manager.get_device("drone-001") == null, "Device removed")
    check(board.connected, "Preserve other connection")

    print("\nResults: ", total - failures, "/", total, " tests passed.")

    quit(0 if failures == 0 else 1)
