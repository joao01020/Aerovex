extends SceneTree

const CorporateNetwork = preload(
    "res://scripts/network/corporate_network.gd"
)

const NetworkRegistry = preload(
    "res://scripts/network/network_registry.gd"
)

const VirtualRouter = preload(
    "res://scripts/network/virtual_router.gd"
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
    var registry := NetworkRegistry.new()

    var building_position := Vector3(
        -42.5, 0.2, -29.5
    )

    var building_transform := Transform3D(
        Basis.IDENTITY,
        building_position
    )

    check(
        not CorporateNetwork.install(
            null,
            building_transform
        ),
        "Null registry rejected"
    )

    check(
        CorporateNetwork.install(
            registry,
            building_transform
        ),
        "Corporate network installed"
    )

    check(
        registry.get_device_count() == 2,
        "Two virtual devices registered"
    )

    check(
        not CorporateNetwork.install(
            registry,
            building_transform
        ),
        "Duplicate installation rejected"
    )

    check(
        registry.get_device_count() == 2,
        "Duplicate installation preserves registry"
    )

    var router := registry.get_device(
        CorporateNetwork.ROUTER_ID
    ) as VirtualRouter

    var server := registry.get_device(
        CorporateNetwork.SERVER_ID
    ) as VirtualServer

    check(router != null, "Corporate router exists")
    check(server != null, "Corporate server exists")

    if router == null or server == null:
        quit(1)
        return

    check(
        router.network_name == "CORP-NET-01",
        "Corporate network name"
    )

    check(
        server.display_name == "CORP-SRV-01",
        "Corporate server name"
    )

    check(
        router.world_position.is_equal_approx(
            building_position + Vector3(0, 16.2, -4.5)
        ),
        "Router world position"
    )

    check(
        server.world_position.is_equal_approx(
            building_position + Vector3(2, 16.2, -2)
        ),
        "Server world position"
    )

    check(
        router.is_protected(),
        "Corporate network protected"
    )

    check(
        server.requires_authentication(),
        "Corporate server protected"
    )

    check(
        router.has_connected_device(
            CorporateNetwork.SERVER_ID
        ),
        "Server connected to corporate router"
    )

    check(
        registry.get_available_servers(
            CorporateNetwork.ROUTER_ID
        ).size() == 1,
        "Corporate server available"
    )

    check(
        server.has_file("system.hurtip"),
        "Mission file exists"
    )

    check(
        server.has_file("config.dat"),
        "Configuration file exists"
    )

    check(
        server.has_file("access.log"),
        "Access log exists"
    )

    check(
        server.get_file_count() == 3,
        "Complete corporate storage"
    )

    check(
        server.get_file_size("system.hurtip") > 0,
        "Mission file is not empty"
    )

    check(
        server.read_file("system.hurtip").get(
            "content", ""
        ) == CorporateNetwork.SYSTEM_CONTENT,
        "Mission file content preserved"
    )

    var ground_position := (
        building_position + Vector3(0, 0, -8.5)
    )

    check(
        registry.scan_networks(
            ground_position
        ).is_empty(),
        "Network unavailable from ground level"
    )

    check(
        not CorporateNetwork.can_access(
            registry,
            ground_position
        ),
        "Ground level access blocked"
    )

    var exterior_position := (
        building_position + Vector3(0, 16.2, -8.5)
    )

    check(
        registry.scan_networks(
            exterior_position
        ).size() == 1,
        "Network detected outside building"
    )

    check(
        is_equal_approx(
            router.get_signal_strength(
                exterior_position
            ),
            0.6
        ),
        "Exterior signal reaches 60 percent"
    )

    check(
        CorporateNetwork.can_access(
            registry,
            exterior_position
        ),
        "Exterior top-floor access permitted"
    )

    var lower_floor := (
        building_position + Vector3(0, 12.6, -8.5)
    )

    check(
        router.can_access(lower_floor),
        "Lower floor can receive sufficient signal"
    )

    check(
        not CorporateNetwork.can_access(
            registry,
            lower_floor
        ),
        "Lower floor access restricted"
    )

    var rooftop_position := (
        building_position + Vector3(0, 20, -8.5)
    )

    check(
        not CorporateNetwork.can_access(
            registry,
            rooftop_position
        ),
        "Excessive altitude access restricted"
    )

    var distant_position := (
        building_position + Vector3(0, 16.2, -12.5)
    )

    check(
        not CorporateNetwork.can_access(
            registry,
            distant_position
        ),
        "Weak signal access blocked"
    )

    check(
        not CorporateNetwork.can_access(
            registry,
            Vector3(NAN, 0, 0)
        ),
        "Invalid observer position rejected"
    )

    router.set_power(false)

    check(
        not CorporateNetwork.can_access(
            registry,
            exterior_position
        ),
        "Powered-off network inaccessible"
    )

    router.set_power(true)

    check(
        CorporateNetwork.can_access(
            registry,
            exterior_position
        ),
        "Network access restored"
    )

    var rotated_registry := NetworkRegistry.new()

    var rotated_transform := Transform3D(
        Basis(Vector3.UP, PI / 2.0),
        building_position
    )

    check(
        CorporateNetwork.install(
            rotated_registry,
            rotated_transform
        ),
        "Rotated building installation"
    )

    var rotated_router := rotated_registry.get_device(
        CorporateNetwork.ROUTER_ID
    ) as VirtualRouter

    check(
        rotated_router != null
        and rotated_router.world_position.is_equal_approx(
            rotated_transform * CorporateNetwork.ROUTER_OFFSET
        ),
        "Router follows building rotation"
    )

    check(
        CorporateNetwork.can_access(
            rotated_registry,
            rotated_transform * Vector3(0, 16.2, -8.5)
        ),
        "Rotated building exterior accessible"
    )

    print("")
    print("===== CORPORATE NETWORK TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
