extends SceneTree

const AuthenticationService = preload(
    "res://scripts/network/web/authentication_service.gd"
)

const SERVER_ID := "cctv-server-001"
const USERNAME := "admin"
const PASSWORD := "cctv-demo-42"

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
    var service := AuthenticationService.new()

    check(
        service.get_session_count() == 0,
        "Service starts without sessions"
    )

    check(
        not service.register_account("", USERNAME, PASSWORD),
        "Empty server rejected"
    )

    check(
        not service.register_account(SERVER_ID, "", PASSWORD),
        "Empty username rejected"
    )

    check(
        not service.register_account(SERVER_ID, USERNAME, ""),
        "Empty password rejected"
    )

    check(
        service.register_account(SERVER_ID, USERNAME, PASSWORD),
        "Administrator registered"
    )

    check(
        not service.register_account(SERVER_ID, USERNAME, PASSWORD),
        "Duplicate account rejected"
    )

    check(
        not service.authenticate("unknown", USERNAME, PASSWORD),
        "Unknown server rejected"
    )

    check(
        not service.authenticate(SERVER_ID, "unknown", PASSWORD),
        "Unknown user rejected"
    )

    check(
        not service.authenticate(SERVER_ID, USERNAME, "incorrect"),
        "Incorrect password rejected"
    )

    check(
        not service.is_authenticated(SERVER_ID),
        "Failed authentication creates no session"
    )

    check(
        service.authenticate(SERVER_ID, USERNAME, PASSWORD),
        "Correct credentials accepted"
    )

    check(
        service.is_authenticated(SERVER_ID),
        "Authenticated session available"
    )

    check(
        service.get_session_user(SERVER_ID) == USERNAME,
        "Session username matches"
    )

    check(
        service.get_session_count() == 1,
        "Session count updated"
    )

    check(
        not service.is_authenticated("another-server"),
        "Sessions isolated by server"
    )

    check(
        service.register_account(
            "another-server", USERNAME, "another-password"
        ),
        "Independent server account registered"
    )

    check(
        not service.authenticate(
            "another-server", USERNAME, PASSWORD
        ),
        "Credentials isolated by server"
    )

    check(
        service.authenticate(
            "another-server", USERNAME, "another-password"
        ),
        "Second server authentication accepted"
    )

    check(
        service.get_session_count() == 2,
        "Independent sessions available"
    )

    check(
        service.logout(SERVER_ID),
        "Logout successful"
    )

    check(
        not service.is_authenticated(SERVER_ID),
        "Session removed after logout"
    )

    check(
        service.get_session_user(SERVER_ID).is_empty(),
        "Logged out user unavailable"
    )

    check(
        not service.logout(SERVER_ID),
        "Repeated logout rejected"
    )

    check(
        service.is_authenticated("another-server"),
        "Other session preserved"
    )

    check(
        service.logout("another-server"),
        "Second session removed"
    )

    check(
        service.get_session_count() == 0,
        "All sessions closed"
    )

    print("\n===== AUTHENTICATION SERVICE SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
