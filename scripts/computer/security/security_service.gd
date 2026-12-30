extends RefCounted

signal changed

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)


const ALERT_TITLE: String = "Ameaça detectada"

const ALERT_MESSAGE: String = (
    "Uma atividade maliciosa foi detectada e bloqueada. "
    + "Não foi possível identificar a origem da ameaça."
)

const DEEP_SCAN_DURATION: float = 5.0

var _events: Dictionary = {}


func schedule_blocked_threat(
    event_id: String,
    delay: float = 5.0
) -> bool:
    if event_id.strip_edges().is_empty():
        return false

    if _events.has(event_id):
        return false

    _events[event_id] = {
        "id": event_id,
        "status": "pending",
        "origin": "unknown",
        "file": "unidentified",
        "risk": "high",
        "remaining": maxf(delay, 0.0),
        "alerted": false,
        "quarantined": false,
        "analysis": "not_started",
        "analysis_remaining": 0.0,
        "report_reviewed": false
    }

    return true


func update(
    delta: float,
    computer_open: bool
) -> Array[Dictionary]:
    var reports: Array[Dictionary] = []

    for event_id in _events:
        var event: Dictionary = _events[event_id]

        if event["status"] == "pending":
            event["remaining"] = maxf(
                float(event["remaining"]) - delta,
                0.0
            )

            if event["remaining"] <= 0.0:
                event["status"] = "blocked"
                changed.emit()

        if event["analysis"] == "running":
            event["analysis_remaining"] = maxf(
                float(event["analysis_remaining"]) - delta,
                0.0
            )

            if event["analysis_remaining"] <= 0.0:
                event["analysis"] = "completed"
                changed.emit()

        if (
            computer_open
            and event["status"] == "blocked"
            and not event["alerted"]
        ):
            reports.append(event.duplicate(true))

    return reports


func mark_alerted(event_id: String) -> void:
    if _events.has(event_id):
        _events[event_id]["alerted"] = true


func get_event(event_id: String) -> Dictionary:
    var event: Dictionary = _events.get(event_id, {})
    return event.duplicate(true)


func get_history() -> Array[Dictionary]:
    var history: Array[Dictionary] = []

    for event_id in _events:
        history.append(get_event(event_id))

    return history


func begin_deep_scan(event_id: String) -> bool:
    if not _events.has(event_id):
        return false

    var event: Dictionary = _events[event_id]

    if event["status"] != "blocked":
        return false

    if event["analysis"] != "not_started":
        return false

    event["analysis"] = "running"
    event["analysis_remaining"] = DEEP_SCAN_DURATION

    changed.emit()

    return true


func get_analysis_progress(event_id: String) -> float:
    if not _events.has(event_id):
        return 0.0

    var event: Dictionary = _events[event_id]

    match event["analysis"]:
        "completed":
            return 1.0

        "running":
            return clampf(
                1.0 - (
                    float(event["analysis_remaining"])
                    / DEEP_SCAN_DURATION
                ),
                0.0,
                1.0
            )

    return 0.0


func review_report(event_id: String) -> bool:
    if not _events.has(event_id):
        return false

    var event: Dictionary = _events[event_id]

    if event["analysis"] != "completed":
        return false

    if event["report_reviewed"]:
        return false

    event["report_reviewed"] = true

    changed.emit()

    return true


func trace_origin(event_id: String) -> bool:
    if not _events.has(event_id):
        return false

    if event_id not in [
        "mission-02:unknown-threat",
        "debug:security-threat"
    ]:
        return false

    var event: Dictionary = _events[event_id]

    if event["analysis"] != "completed":
        return false

    if not event["report_reviewed"]:
        return false

    if event["origin"] != "unknown":
        return false

    event["origin"] = "usb"
    event["file"] = USBData.FILENAME
    event["file_path"] = USBData.DOWNLOAD_PATH

    changed.emit()

    return true


func quarantine_threat(
    event_id: String,
    filesystem
) -> bool:
    if not _events.has(event_id):
        return false

    if filesystem == null:
        return false

    var event: Dictionary = _events[event_id]

    if event["origin"] != "usb":
        return false

    if event["quarantined"]:
        return false

    var path: String = str(event["file_path"])

    if path != USBData.DOWNLOAD_PATH:
        return false

    var debug_mode: bool = (
        OS.is_debug_build()
        and "--test-security-alert" in OS.get_cmdline_user_args()
        and event_id == "debug:security-threat"
    )

    if debug_mode and not filesystem.exists(path):
        if not filesystem.write_protected_file(
            path,
            USBData.PROTECTED_CONTENT
        ):
            return false

    if not filesystem.quarantine_protected_file(path):
        return false

    event["quarantined"] = true

    changed.emit()

    return true
