extends SceneTree

const VirtualWebService = preload(
    "res://scripts/network/web/virtual_web_service.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func _initialize() -> void:
    var service := VirtualWebService.new()

    var information := {
        "id": "cctv-server-001",
        "name": "CCTV-SRV-01",
        "type": "surveillance",
        "authentication_required": true
    }

    check(
        service.get_server_count() == 0,
        "Registry starts empty"
    )

    check(
        service.normalize_address("http://10.20.0.10")
            == "10.20.0.10",
        "HTTP address normalization"
    )

    check(
        service.normalize_address(" HTTPS://10.20.0.10/ ")
            == "10.20.0.10",
        "HTTPS address normalization"
    )

    check(
        service.is_valid_address("10.20.0.10"),
        "Valid IPv4 address"
    )

    check(
        not service.is_valid_address(""),
        "Empty address rejected"
    )

    check(
        not service.is_valid_address("999.20.0.10"),
        "Invalid IPv4 rejected"
    )

    check(
        not service.is_valid_address("example.com"),
        "External hostname rejected"
    )

    check(
        not service.is_valid_address("10.20.0.10/login"),
        "Unsupported path rejected"
    )

    check(
        not service.register_server("10.20.0.10", {}),
        "Empty server information rejected"
    )

    check(
        service.register_server(
            "10.20.0.10", information
        ),
        "Surveillance server registered"
    )

    check(
        service.get_server_count() == 1,
        "Server count updated"
    )

    check(
        service.has_server("http://10.20.0.10"),
        "Server found through HTTP address"
    )

    check(
        not service.register_server(
            "http://10.20.0.10/", information
        ),
        "Duplicate server rejected"
    )

    check(
        service.resolve("10.20.0.10") == information,
        "Server information resolved"
    )

    check(
        service.resolve("10.20.0.99").is_empty(),
        "Unknown server returns empty result"
    )

    information["name"] = "Modified"

    check(
        service.resolve("10.20.0.10")["name"]
            == "CCTV-SRV-01",
        "Registered information isolated"
    )

    var resolved := service.resolve("10.20.0.10")
    resolved["name"] = "Modified again"

    check(
        service.resolve("10.20.0.10")["name"]
            == "CCTV-SRV-01",
        "Resolved information isolated"
    )

    check(
        service.get_addresses().has("10.20.0.10"),
        "Registered address listed"
    )

    check(
        service.unregister_server("http://10.20.0.10"),
        "Server removed"
    )

    check(
        not service.has_server("10.20.0.10"),
        "Removed server unavailable"
    )

    check(
        not service.unregister_server("10.20.0.10"),
        "Repeated removal rejected"
    )

    check(
        service.get_server_count() == 0,
        "Registry empty after removal"
    )

    print("\n===== VIRTUAL WEB SERVICE SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
