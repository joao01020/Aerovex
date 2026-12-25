extends SceneTree

const SecurityService = preload(
    "res://scripts/computer/security/security_service.gd"
)

var failures: int = 0
var passed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failures += 1
        print("[FAIL] ", description)


func _initialize() -> void:
    var security := SecurityService.new()
    var event_id := "test:unknown-threat"

    check(
        security.schedule_blocked_threat(event_id, 5.0),
        "Threat event registered"
    )

    check(
        not security.schedule_blocked_threat(event_id),
        "Duplicate event rejected"
    )

    check(
        security.update(4.0, true).is_empty(),
        "Alert respects detection delay"
    )

    check(
        security.update(1.0, false).is_empty(),
        "Alert waits for computer access"
    )

    var event := security.get_event(event_id)

    check(
        event["status"] == "blocked",
        "Threat blocked"
    )

    check(
        event["origin"] == "unknown",
        "Threat origin remains unknown"
    )

    check(
        event["file"] == "unidentified",
        "Malicious file remains unidentified"
    )

    check(
        security.update(0.1, true).size() == 1,
        "Alert delivered when computer opens"
    )

    security.mark_alerted(event_id)

    check(
        security.update(1.0, true).is_empty(),
        "Repeated alert prevented"
    )

    check(
        security.get_history().size() == 1,
        "Security event retained in history"
    )

    print("")
    print("[RESULT] Passed: ", passed)
    print("[RESULT] Failed: ", failures)

    quit(1 if failures > 0 else 0)
