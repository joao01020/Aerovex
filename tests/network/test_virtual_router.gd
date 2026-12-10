extends SceneTree

const VirtualDevice = preload(
    "res://scripts/network/virtual_device.gd"
)

const VirtualRouter = preload(
    "res://scripts/network/virtual_router.gd"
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

    var router := VirtualRouter.new(
        "router-001",
        "CORP-NET-01",
        origin,
        10.0,
        VirtualRouter.SecurityLevel.STANDARD
    )

    check(router.is_valid(), "Valid router")
    check(router.is_operational(), "Operational router")

    check(
        router.device_type == VirtualDevice.DeviceType.WIFI_ROUTER,
        "Correct device type"
    )

    check(
        router.network_name == "CORP-NET-01",
        "Correct network name"
    )

    check(
        router.is_protected(),
        "Protected network"
    )

    check(
        router.get_security_name() == "standard",
        "Standard security level"
    )

    check(
        router.is_discoverable(origin),
        "Network discoverable at origin"
    )

    check(
        not router.is_discoverable(Vector3.ZERO),
        "Network unavailable at ground level"
    )

    check(
        router.can_access(origin + Vector3(4, 0, 0)),
        "Access with sufficient signal"
    )

    check(
        not router.can_access(origin + Vector3(8, 0, 0)),
        "Access blocked by weak signal"
    )

    router.hidden_network = true

    check(
        not router.is_discoverable(origin),
        "Hidden network excluded"
    )

    check(
        router.is_discoverable(origin, true),
        "Hidden network explicitly included"
    )

    router.hidden_network = false

    check(
        router.get_connected_device_count() == 0,
        "Initially empty topology"
    )

    var events: Array[int] = []

    router.topology_changed.connect(
        func() -> void:
            events.append(1)
    )

    check(
        router.connect_device("server-001"),
        "Server connected"
    )

    check(
        router.has_connected_device("server-001"),
        "Connected server recognized"
    )

    check(
        router.get_connected_device_count() == 1,
        "Connected device count"
    )

    check(
        not router.connect_device("server-001"),
        "Duplicate device rejected"
    )

    check(
        not router.connect_device(""),
        "Empty identifier rejected"
    )

    check(
        not router.connect_device("   "),
        "Whitespace identifier rejected"
    )

    check(
        not router.connect_device("router-001"),
        "Self connection rejected"
    )

    check(
        router.connect_device("camera-001"),
        "Second device connected"
    )

    check(
        router.get_connected_device_count() == 2,
        "Multiple connected devices"
    )

    var devices := router.get_connected_devices()

    devices.clear()

    check(
        router.get_connected_device_count() == 2,
        "Topology copy protects internal state"
    )

    check(
        router.disconnect_device("camera-001"),
        "Device disconnected"
    )

    check(
        not router.has_connected_device("camera-001"),
        "Disconnected device removed"
    )

    check(
        not router.disconnect_device("unknown"),
        "Unknown device rejected"
    )

    check(
        events.size() == 3,
        "Topology signals emitted correctly"
    )

    router.set_power(false)

    check(
        not router.is_discoverable(origin),
        "Powered-off network unavailable"
    )

    check(
        router.get_signal_strength(origin) == 0.0,
        "Powered-off network has no signal"
    )

    check(
        router.has_connected_device("server-001"),
        "Topology preserved during power loss"
    )

    router.set_power(true)

    check(
        router.is_discoverable(origin),
        "Network restored"
    )

    router.security_level = VirtualRouter.SecurityLevel.OPEN

    check(
        not router.is_protected(),
        "Open network is unprotected"
    )

    check(
        router.get_security_name() == "open",
        "Open security name"
    )

    router.security_level = VirtualRouter.SecurityLevel.BASIC

    check(
        router.get_security_name() == "basic",
        "Basic security name"
    )

    router.security_level = VirtualRouter.SecurityLevel.ADVANCED

    check(
        router.get_security_name() == "advanced",
        "Advanced security name"
    )

    var information := router.get_information()

    check(
        information["network_name"] == "CORP-NET-01",
        "Network information"
    )

    check(
        information["security_level"] == "advanced",
        "Security information"
    )

    check(
        information["connected_devices"].has("server-001"),
        "Topology information"
    )

    check(
        information["protected"] == true,
        "Protection information"
    )

    var invalid_router := VirtualRouter.new()

    check(
        not invalid_router.is_valid(),
        "Invalid router rejected"
    )

    print("")
    print("===== VIRTUAL ROUTER TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
