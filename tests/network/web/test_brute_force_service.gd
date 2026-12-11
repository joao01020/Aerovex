extends SceneTree

const WebRuntime = preload(
    "res://scripts/network/web/web_runtime.gd"
)

const BruteForceService = preload(
    "res://scripts/network/web/brute_force_service.gd"
)

const CredentialDictionary = preload(
    "res://scripts/network/web/credential_dictionary.gd"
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
    var runtime := WebRuntime.new()
    var brute := BruteForceService.new()

    check(runtime.initialize(), "Runtime initialized")

    check(
        CredentialDictionary.has_dictionary("basic.list"),
        "Basic dictionary available"
    )

    check(
        not CredentialDictionary.has_dictionary("unknown"),
        "Unknown dictionary rejected"
    )

    check(
        brute.get_state() == BruteForceService.State.IDLE,
        "Initial state is idle"
    )

    check(
        not brute.start(
            runtime, "10.20.0.99", "admin", "basic.list"
        ),
        "Unknown virtual server rejected"
    )

    check(
        not brute.start(
            runtime, "10.20.0.10", "", "basic.list"
        ),
        "Empty username rejected"
    )

    check(
        not brute.start(
            runtime, "10.20.0.10", "admin", "unknown"
        ),
        "Invalid dictionary rejected"
    )

    check(
        brute.start(
            runtime, "http://10.20.0.10", "admin", "basic.list"
        ),
        "Valid simulation started"
    )

    check(brute.is_running(), "Running state active")

    check(
        not brute.start(
            runtime, "10.20.0.10", "admin", "basic.list"
        ),
        "Concurrent operation rejected"
    )

    brute.update(3.0)

    check(
        is_equal_approx(brute.get_progress(), 0.5),
        "Progress reaches fifty percent"
    )

    check(
        brute.get_processed_entries() == 500,
        "Simulated entry count correct"
    )

    check(
        brute.get_result().is_empty(),
        "Result hidden before completion"
    )

    brute.update(-1.0)

    check(
        is_equal_approx(brute.get_progress(), 0.5),
        "Negative delta ignored"
    )

    brute.update(3.0)

    check(
        brute.get_state() == BruteForceService.State.COMPLETED,
        "Simulation completed"
    )

    check(
        brute.get_result() == "cctv-demo-42",
        "Correct fictional credential returned"
    )

    check(
        brute.get_processed_entries() == 1000,
        "All simulated entries processed"
    )

    check(
        not runtime.authentication.is_authenticated(
            WebRuntime.CCTV_SERVER_ID
        ),
        "No automatic authentication"
    )

    check(
        runtime.authentication.authenticate(
            WebRuntime.CCTV_SERVER_ID,
            "admin",
            brute.get_result()
        ),
        "Manual virtual login succeeds"
    )

    runtime.authentication.logout(WebRuntime.CCTV_SERVER_ID)

    check(
        brute.start(
            runtime, "10.20.0.10", "invalid", "basic.list"
        ),
        "New simulation accepted"
    )

    check(
        brute.get_result().is_empty(),
        "Previous result cleared"
    )

    brute.update(6.0)

    check(
        brute.get_state() == BruteForceService.State.FAILED,
        "Incorrect username produces failure"
    )

    check(
        brute.get_result().is_empty(),
        "Failed simulation has no credential"
    )

    check(
        brute.start(
            runtime, "10.20.0.10", "admin", "basic.list"
        ),
        "Simulation can restart"
    )

    check(brute.cancel(), "Running operation cancelled")

    brute.update(10.0)

    check(
        brute.get_state() == BruteForceService.State.CANCELLED,
        "Cancelled operation remains cancelled"
    )

    check(
        brute.get_result().is_empty(),
        "Cancelled operation has no result"
    )

    check(
        not brute.cancel(),
        "Repeated cancellation rejected"
    )

    print("\n===== BRUTE SERVICE SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
