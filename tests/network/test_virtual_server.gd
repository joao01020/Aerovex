extends SceneTree

const VirtualDevice = preload(
    "res://scripts/network/virtual_device.gd"
)

const VirtualServer = preload(
    "res://scripts/network/virtual_server.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        push_error("[FAIL] " + description)


func run_tests() -> void:
    var origin := Vector3(0, 16, 0)

    var server := VirtualServer.new(
        "server-001",
        "CORP-SRV-01",
        origin,
        "router-001"
    )

    check(server.is_valid(), "Valid server")

    check(
        server.is_operational(),
        "Operational by default"
    )

    check(
        server.device_type == VirtualDevice.DeviceType.SERVER,
        "Correct device type"
    )

    check(
        server.display_name == "CORP-SRV-01",
        "Correct server name"
    )

    check(
        server.network_id == "router-001",
        "Associated network"
    )

    check(
        server.is_connected_to("router-001"),
        "Correct network recognized"
    )

    check(
        not server.is_connected_to("unknown"),
        "Unknown network rejected"
    )

    check(
        server.requires_authentication(),
        "Protected by default"
    )

    check(
        server.get_file_count() == 0,
        "Initially empty storage"
    )

    var storage_events: Array[int] = []

    server.storage_changed.connect(
        func() -> void:
            storage_events.append(1)
    )

    var content := 'view("AEROVEX")'

    check(
        server.add_file("system.hurtip", content),
        "Hurtip file created"
    )

    check(
        server.has_file("system.hurtip"),
        "Hurtip file exists"
    )

    check(
        not server.add_file("system.hurtip", "modified"),
        "Duplicate file rejected"
    )

    check(
        server.add_file("config.dat", "status=active"),
        "Configuration file created"
    )

    check(
        server.add_file("access.log", "system initialized"),
        "Log file created"
    )

    check(
        server.get_file_count() == 3,
        "Correct file count"
    )

    check(
        server.get_file_list() == [
            "access.log",
            "config.dat",
            "system.hurtip"
        ],
        "Sorted file listing"
    )

    var result := server.read_file("system.hurtip")

    check(
        result.get("success", false),
        "Hurtip file retrieved"
    )

    check(
        result.get("content", "") == content,
        "File content preserved"
    )

    check(
        result.get("filename", "") == "system.hurtip",
        "Filename preserved"
    )

    check(
        result.get("size", -1)
        == content.to_utf8_buffer().size(),
        "Correct file size"
    )

    check(
        not server.read_file("unknown.dat").get("success", false),
        "Missing file rejected"
    )

    check(
        server.get_file_size("unknown.dat") == -1,
        "Missing file size"
    )

    check(
        not server.add_file("", "data"),
        "Empty filename rejected"
    )

    check(
        not server.add_file("   ", "data"),
        "Whitespace filename rejected"
    )

    check(
        not server.add_file("../system.hurtip", "data"),
        "Relative path rejected"
    )

    check(
        not server.add_file("/system.hurtip", "data"),
        "Absolute path rejected"
    )

    check(
        not server.add_file("folder\\file.dat", "data"),
        "Backslash path rejected"
    )

    check(
        not server.add_file("C:file.dat", "data"),
        "Drive path rejected"
    )

    check(
        not server.add_file("file\n.dat", "data"),
        "Invalid filename rejected"
    )

    check(
        server.add_file("empty.dat", ""),
        "Empty file supported"
    )

    check(
        server.get_file_size("empty.dat") == 0,
        "Empty file size"
    )

    check(
        server.read_file("empty.dat").get("success", false),
        "Empty file retrieved"
    )

    check(
        server.add_file("utf8.dat", "Ola\u00e1"),
        "UTF-8 file supported"
    )

    check(
        server.get_file_size("utf8.dat") == 5,
        "UTF-8 byte size"
    )

    var listing := server.get_file_list()

    listing.clear()

    check(
        server.get_file_count() == 5,
        "File listing protects internal storage"
    )

    check(
        server.remove_file("empty.dat"),
        "File removed"
    )

    check(
        not server.has_file("empty.dat"),
        "Removed file unavailable"
    )

    check(
        not server.remove_file("unknown.dat"),
        "Unknown removal rejected"
    )

    check(
        storage_events.size() == 6,
        "Storage signals emitted correctly"
    )

    server.set_power(false)

    check(
        not server.is_operational(),
        "Powered-off server unavailable"
    )

    check(
        not server.read_file("system.hurtip").get("success", false),
        "Read blocked during power loss"
    )

    check(
        server.has_file("system.hurtip"),
        "File preserved during power loss"
    )

    server.set_power(true)

    check(
        server.is_operational(),
        "Server power restored"
    )

    var fault_events: Array[bool] = []

    server.fault_changed.connect(
        func(value: bool) -> void:
            fault_events.append(value)
    )

    server.set_fault(true)

    check(
        not server.is_operational(),
        "Faulty server unavailable"
    )

    check(
        not server.read_file("system.hurtip").get("success", false),
        "Read blocked during fault"
    )

    server.set_fault(true)

    check(
        fault_events.size() == 1,
        "Repeated fault state is idempotent"
    )

    server.set_fault(false)

    check(
        server.is_operational(),
        "Server recovered"
    )

    check(
        fault_events.size() == 2,
        "Fault recovery signal emitted"
    )

    check(
        server.read_file("system.hurtip").get("content", "")
        == content,
        "File preserved after recovery"
    )

    var expected_size: int = 0

    for filename in server.get_file_list():
        expected_size += server.get_file_size(filename)

    check(
        server.get_storage_size() == expected_size,
        "Correct total storage size"
    )

    var information := server.get_information()

    check(
        information["network_id"] == "router-001",
        "Network information"
    )

    check(
        information["file_count"] == 4,
        "Storage information"
    )

    check(
        information["fault"] == false,
        "Fault information"
    )

    check(
        information["operational"] == true,
        "Operational information"
    )

    var invalid_server := VirtualServer.new()

    check(
        not invalid_server.is_valid(),
        "Invalid server rejected"
    )

    server.protected_access = false

    check(
        not server.requires_authentication(),
        "Unprotected server supported"
    )

    print("")
    check(
        not server.is_valid_filename("file" + String.chr(1)),
        "Control character rejected"
    )

    check(
        not server.is_valid_filename("file" + String.chr(31)),
        "Unit separator rejected"
    )

    check(
        not server.is_valid_filename("file" + String.chr(127)),
        "DEL character rejected"
    )

    check(
        server.is_valid_filename("system.hurtip"),
        "Hurtip filename remains valid"
    )

    check(
        server.is_valid_filename("documento_á.dat"),
        "Unicode filename supported"
    )

    print("===== VIRTUAL SERVER TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
