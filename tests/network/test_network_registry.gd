extends SceneTree

const VirtualDevice = preload(
    "res://scripts/network/virtual_device.gd"
)

const VirtualRouter = preload(
    "res://scripts/network/virtual_router.gd"
)

const VirtualServer = preload(
    "res://scripts/network/virtual_server.gd"
)

const NetworkRegistry = preload(
    "res://scripts/network/network_registry.gd"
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
    var registry := NetworkRegistry.new()
    var origin := Vector3(0, 16, 0)

    var router := VirtualRouter.new(
        "router-001",
        "CORP-NET-01",
        origin,
        10.0
    )

    var secondary := VirtualRouter.new(
        "router-002",
        "CORP-NET-02",
        origin + Vector3(6, 0, 0),
        10.0
    )

    var server := VirtualServer.new(
        "server-001",
        "CORP-SRV-01",
        origin,
        "router-001"
    )

    server.add_file(
        "system.hurtip",
        'view("AEROVEX")'
    )

    check(
        registry.get_device_count() == 0,
        "Initially empty registry"
    )

    check(
        not registry.register_device(null),
        "Null device rejected"
    )

    check(
        not registry.register_device(VirtualDevice.new()),
        "Invalid device rejected"
    )

    var registered: Array[String] = []

    registry.device_registered.connect(
        func(id: String) -> void:
            registered.append(id)
    )

    check(
        registry.register_device(router),
        "Primary router registered"
    )

    check(
        registry.register_device(secondary),
        "Secondary router registered"
    )

    check(
        registry.register_device(server),
        "Server registered"
    )

    check(
        not registry.register_device(router),
        "Duplicate device rejected"
    )

    check(
        registered.size() == 3,
        "Registration signals emitted"
    )

    check(
        registry.get_device_count() == 3,
        "Correct device count"
    )

    check(
        registry.has_device("router-001"),
        "Router exists"
    )

    check(
        registry.get_device("server-001") == server,
        "Server retrieved"
    )

    check(
        registry.get_device("unknown") == null,
        "Unknown device returns null"
    )

    check(
        registry.get_devices_by_type(
            VirtualDevice.DeviceType.WIFI_ROUTER
        ).size() == 2,
        "Router type filtering"
    )

    check(
        registry.get_devices_by_type(
            VirtualDevice.DeviceType.SERVER
        ).size() == 1,
        "Server type filtering"
    )

    var devices := registry.get_all_devices()

    devices.clear()

    check(
        registry.get_device_count() == 3,
        "Device listing protects registry"
    )

    check(
        not registry.connect_devices(
            "unknown",
            "server-001"
        ),
        "Unknown router rejected"
    )

    check(
        not registry.connect_devices(
            "router-001",
            "unknown"
        ),
        "Unknown target rejected"
    )

    check(
        not registry.connect_devices(
            "router-001",
            "router-001"
        ),
        "Self connection rejected"
    )

    check(
        not registry.connect_devices(
            "router-002",
            "server-001"
        ),
        "Incorrect server network rejected"
    )

    check(
        registry.connect_devices(
            "router-001",
            "server-001"
        ),
        "Server connected to correct network"
    )

    check(
        not registry.connect_devices(
            "router-001",
            "server-001"
        ),
        "Duplicate connection rejected"
    )

    check(
        registry.get_connected_devices(
            "router-001"
        ).size() == 1,
        "Connected device retrieved"
    )

    check(
        registry.get_available_servers(
            "router-001"
        ).size() == 1,
        "Operational server discovered"
    )

    check(
        registry.get_available_servers(
            "router-002"
        ).is_empty(),
        "Server isolated from other network"
    )

    check(
        registry.scan_networks(Vector3.ZERO).is_empty(),
        "Networks unavailable at ground level"
    )

    var results := registry.scan_networks(origin)

    check(
        results.size() == 2,
        "Two networks detected"
    )

    check(
        results.size() == 2
        and results[0]["id"] == "router-001",
        "Strongest network listed first"
    )

    check(
        results.size() == 2
        and is_equal_approx(results[0]["signal"], 1.0),
        "Maximum signal reported"
    )

    check(
        results.size() == 2
        and is_equal_approx(
            results[1]["signal_percentage"],
            40.0
        ),
        "Secondary signal reported"
    )

    check(
        results.size() == 2
        and results[0]["accessible"],
        "Accessible network identified"
    )

    check(
        registry.scan_networks(
            Vector3(NAN, 0, 0)
        ).is_empty(),
        "Invalid observer rejected"
    )

    secondary.hidden_network = true

    check(
        registry.scan_networks(origin).size() == 1,
        "Hidden network excluded"
    )

    check(
        registry.scan_networks(origin, true).size() == 2,
        "Hidden network included explicitly"
    )

    secondary.hidden_network = false

    router.set_power(false)

    check(
        registry.scan_networks(origin).size() == 1,
        "Powered-off network excluded"
    )

    check(
        registry.get_available_servers(
            "router-001"
        ).is_empty(),
        "Servers unavailable when router is off"
    )

    router.set_power(true)
    server.set_fault(true)

    check(
        registry.get_available_servers(
            "router-001"
        ).is_empty(),
        "Faulty server excluded"
    )

    server.set_fault(false)

    check(
        registry.get_available_servers(
            "router-001"
        ).size() == 1,
        "Recovered server available"
    )

    check(
        server.has_file("system.hurtip"),
        "Mission file preserved"
    )

    check(
        not registry.remove_device("router-001"),
        "Router with dependent server preserved"
    )

    check(
        registry.disconnect_devices(
            "router-001",
            "server-001"
        ),
        "Server disconnected"
    )

    check(
        registry.get_available_servers(
            "router-001"
        ).is_empty(),
        "Disconnected server unavailable"
    )

    check(
        not registry.disconnect_devices(
            "router-001",
            "server-001"
        ),
        "Repeated disconnection rejected"
    )

    check(
        not registry.remove_device("router-001"),
        "Router dependency still protected"
    )

    check(
        registry.connect_devices(
            "router-001",
            "server-001"
        ),
        "Server reconnected"
    )

    var removed: Array[String] = []

    registry.device_removed.connect(
        func(id: String) -> void:
            removed.append(id)
    )

    check(
        registry.remove_device("server-001"),
        "Server removed"
    )

    check(
        not router.has_connected_device("server-001"),
        "Topology cleaned after removal"
    )

    check(
        registry.remove_device("router-001"),
        "Unused router removed"
    )

    check(
        registry.remove_device("router-002"),
        "Secondary router removed"
    )

    check(
        not registry.remove_device("unknown"),
        "Unknown removal rejected"
    )

    check(
        removed.size() == 3,
        "Removal signals emitted"
    )

    check(
        registry.get_device_count() == 0,
        "Registry empty after cleanup"
    )

    print("")
    print("===== NETWORK REGISTRY TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
