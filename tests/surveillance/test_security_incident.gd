extends SceneTree

const Incident = preload(
    "res://scripts/surveillance/security_incident.gd"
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
    var incident := Incident.new()
    var launch := Vector3(37.0, 0.2, -6.5)

    check(
        not incident.is_active(),
        "Incident starts inactive"
    )

    check(
        not incident.begin("", launch),
        "Empty camera identifier rejected"
    )

    check(
        not incident.begin("camera-001", Vector3(INF, 0, 0)),
        "Invalid launch position rejected"
    )

    check(
        not incident.resolve(),
        "Inactive incident cannot be resolved"
    )

    check(
        incident.begin("camera-001", launch),
        "Incident successfully created"
    )

    check(
        incident.is_active(),
        "Incident becomes active"
    )

    check(
        incident.get_camera_id() == "camera-001",
        "Responsible camera preserved"
    )

    check(
        incident.get_launch_position() == launch,
        "Launch position preserved"
    )

    check(
        incident.get_state() == Incident.State.RETURN_TO_LAUNCH,
        "Return objective activated"
    )

    check(
        not incident.begin("camera-002", Vector3.ZERO),
        "Duplicate incident rejected"
    )

    check(
        not incident.advance(Incident.State.COLLECT_DRONE),
        "Out-of-order transition rejected"
    )

    check(
        not incident.resolve(),
        "Premature resolution rejected"
    )

    check(
        incident.advance(Incident.State.RETURN_TO_LAUNCH),
        "Return objective completed"
    )

    check(
        incident.get_state() == Incident.State.LAND_AND_DISARM,
        "Landing objective activated"
    )

    check(
        incident.advance(Incident.State.LAND_AND_DISARM),
        "Landing objective completed"
    )

    check(
        incident.get_state() == Incident.State.COLLECT_DRONE,
        "Collection objective activated"
    )

    check(
        incident.advance(Incident.State.COLLECT_DRONE),
        "Collection objective completed"
    )

    check(
        incident.get_state() == Incident.State.RETURN_TO_COMPUTER,
        "Computer objective activated"
    )

    check(
        incident.advance(Incident.State.RETURN_TO_COMPUTER),
        "Computer objective completed"
    )

    check(
        incident.get_state() == Incident.State.REMOVE_EVIDENCE,
        "Evidence objective activated"
    )

    check(
        not incident.advance(Incident.State.REMOVE_EVIDENCE),
        "Evidence requires explicit resolution"
    )

    check(
        incident.resolve(),
        "Incident resolved"
    )

    check(
        not incident.is_active(),
        "Resolved incident becomes inactive"
    )

    check(
        not incident.resolve(),
        "Repeated resolution rejected"
    )

    check(
        incident.begin("camera-002", Vector3.ZERO),
        "New incident allowed after resolution"
    )

    check(
        incident.get_camera_id() == "camera-002",
        "New responsible camera recorded"
    )

    print("\n===== SECURITY INCIDENT SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
