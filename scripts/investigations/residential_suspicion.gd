extends RefCounted
## Fictional game rules, no network or hardware operations.
## One instance per residence, shared between transports.
const PROFILES := {
    "vulnerable": {"rate": 1.0, "decay": 0.35, "cooldown": 45.0},
    "intermediate": {"rate": 1.6, "decay": 0.30, "cooldown": 65.0},
    "secure": {"rate": 2.5, "decay": 0.25, "cooldown": 90.0},
    "trap": {"rate": 4.0, "decay": 0.20, "cooldown": 120.0}
}
const RESIDENCES := {"residence_a": "vulnerable"}
const MODERATE := 35.0
const HIGH := 70.0
const LIMIT := 100.0
var profile: Dictionary
var score := 0.0
var active := false
var last_ms := -1
var blocked_until_ms := 0
var session_seconds := 0.0
var detections := 0
const REACTION_SECONDS := 4.0
var alert_until_ms := 0
var alerting := false

func _init(location_id: String = "residence_a") -> void:
    profile = PROFILES[RESIDENCES.get(location_id, "intermediate")].duplicate()

func update(now_ms: int) -> bool:
    if last_ms < 0:
        last_ms = now_ms
        return false
    if now_ms <= last_ms:
        return false
    var dt := float(now_ms - last_ms) / 1000.0
    var previous_ms := last_ms
    last_ms = now_ms
    if alerting:
        if active:
            session_seconds += clampf(float(alert_until_ms - previous_ms) / 1000.0, 0.0, dt)
        if now_ms < alert_until_ms:
            return false
        alerting = false
        active = false
        # Attribute any excess time to cooldown rather than charging suspicion again.
        previous_ms = maxi(previous_ms, alert_until_ms)
        dt = float(now_ms - previous_ms) / 1000.0
    if active:
        var rate := float(profile["rate"])
        var until_limit := maxf(0.0, LIMIT - score) / rate
        session_seconds += minf(dt, until_limit)
        score = minf(LIMIT, score + dt * rate)
        if score >= LIMIT:
            detections += 1
            alerting = true
            alert_until_ms = now_ms + int(REACTION_SECONDS * 1000.0)
            blocked_until_ms = alert_until_ms + int(float(profile["cooldown"]) * 1000.0)
            return true
    else:
        # During enforced cooldown reduce to 45; ordinary idle decay is slower.
        var blocked_dt := clampf(float(blocked_until_ms - previous_ms) / 1000.0, 0.0, dt)
        score = maxf(0.0, score - blocked_dt * 55.0 / float(profile["cooldown"]) - (dt - blocked_dt) * float(profile["decay"]))
    return false

func begin(now_ms: int) -> bool:
    if active:
        return true
    update(now_ms)
    if alerting or now_ms < blocked_until_ms:
        return false
    active = true
    session_seconds = 0.0
    return true

func end(now_ms: int) -> void:
    update(now_ms)
    active = false

func snapshot(now_ms: int) -> Dictionary:
    var blocked := not alerting and now_ms < blocked_until_ms
    var level := "baixa"
    if alerting:
        level = "alertados"
    elif blocked:
        level = "alertados"
    elif score >= HIGH:
        level = "alta"
    elif score >= MODERATE:
        level = "moderada"
    return {"score": score, "level": level, "blocked": blocked, "alerting": alerting,
        "cooldown_seconds": ceili(maxf(0.0, float(blocked_until_ms - now_ms) / 1000.0)) if blocked else 0,
        "session_seconds": int(session_seconds), "active": active, "detections": detections}

static func caption(risk: Dictionary) -> String:
    if bool(risk.get("alerting", false)):
        return "Atividade suspeita detectada"
    if bool(risk.get("blocked", false)):
        return "Moradores alertados · Bloqueio: %d s" % int(risk["cooldown_seconds"])
    return "Suspeita: %s" % str(risk.get("level", "baixa"))

static func tint(risk: Dictionary) -> Color:
    if bool(risk.get("blocked", false)) or float(risk.get("score", 0.0)) >= HIGH:
        return Color("#ff7474")
    if float(risk.get("score", 0.0)) >= MODERATE:
        return Color("#ffbd66")
    return Color("#7fffd0")
# Residential intrusion alert V1
