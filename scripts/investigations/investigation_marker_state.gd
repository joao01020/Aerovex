extends RefCounted
## Persistent investigation marker lifecycle, independent from audio playback.
const SAVE_PATH := "user://investigation_markers.cfg"
static var _loaded := false
static var _started: Dictionary = {}
static var _finished: Dictionary = {}
static var _confirmed_choices: Dictionary = {}

static func _load_state() -> void:
    if _loaded:
        return
    _loaded = true
    var saved := ConfigFile.new()
    if saved.load(SAVE_PATH) == OK:
        for id in saved.get_section_keys("started") if saved.has_section("started") else PackedStringArray():
            if bool(saved.get_value("started", id, false)):
                _started[id] = true
        for id in saved.get_section_keys("finished") if saved.has_section("finished") else PackedStringArray():
            if bool(saved.get_value("finished", id, false)):
                _started[id] = true
                _finished[id] = true
        if saved.has_section("confirmed_choices"):
            for id in saved.get_section_keys("confirmed_choices"):
                var choice := str(saved.get_value("confirmed_choices", id, ""))
                if _finished.has(id) and choice in ["offer_assistance", "ignore", "sell", "blackmail"]:
                    _confirmed_choices[id] = choice
    _restore_nogueira_phase()

static func is_started(location_id: String) -> bool:
    _load_state()
    return _started.has(location_id)

static func is_finished(location_id: String) -> bool:
    _load_state()
    return _finished.has(location_id)

static func is_active(location_id: String) -> bool:
    if location_id == NOGUEIRA_ID:
        _load_state()
        return not _finished.has(location_id) and _nogueira_phase in ["playing", "pending", "continued"]
    return is_started(location_id) and not is_finished(location_id)

static func _save() -> bool:
    var saved := ConfigFile.new()
    for id in _started:
        saved.set_value("started", id, true)
    for id in _finished:
        saved.set_value("finished", id, true)
    for id in _confirmed_choices:
        saved.set_value("confirmed_choices", id, _confirmed_choices[id])
    if saved.save(SAVE_PATH) != OK:
        push_warning("[Investigation] Could not save marker state.")
        return false
    return true

static func mark_started(location_id: String) -> void:
    if location_id.is_empty() or is_started(location_id):
        return
    _started[location_id] = true
    _save()

static func mark_finished(location_id: String) -> bool:
    if not is_started(location_id) or is_finished(location_id):
        return false
    _finished[location_id] = true
    _save()
    return true

# Confirmed investigation decision V1
# One save, shared with the marker state. No rewards or outcome scheduling.
static func confirm_case_decision(location_id: String, action: String) -> bool:
    _load_state()
    if action not in ["offer_assistance", "ignore", "sell", "blackmail"]:
        return false
    if not is_active(location_id) or not is_started(location_id):
        return false
    if location_id == NOGUEIRA_ID and not nogueira_discovery_unlocked():
        return false
    _finished[location_id] = true
    _confirmed_choices[location_id] = action
    if not _save():
        _finished.erase(location_id)
        _confirmed_choices.erase(location_id)
        return false
    return true

static func get_confirmed_choice(location_id: String) -> String:
    _load_state()
    return str(_confirmed_choices.get(location_id, ""))

static func apply_decision(entry: Dictionary) -> bool:
    var id := str(entry.get("case_id", ""))
    if not is_started(id) or is_finished(id):
        return false
    var action := str(entry.get("action", ""))
    var outcome := str(entry.get("outcome", ""))
    if action == "ignore":
        return mark_finished(id)
    if action == "offer_assistance" and outcome in ["refused", "angry", "reported"]:
        return mark_finished(id)
    if action in ["sell", "blackmail", "authorized_service"] and not outcome.is_empty():
        return mark_finished(id)
    return false

# Nogueira marker is derived from the narrative, not a stale legacy flag.
const NOGUEIRA_ID := "residence_a"
const NOGUEIRA_CHOICE_PATH := "user://residence_a_investigation_choice.cfg"
const NOGUEIRA_PREVIOUS_PATH := "user://residence_a_investigation_second.cfg"
static var _nogueira_phase := "ready"

static func _restore_nogueira_phase() -> void:
    var config := ConfigFile.new()
    var phase := "ready"
    if config.load(NOGUEIRA_CHOICE_PATH) == OK:
        phase = str(config.get_value("event", "state", "ready"))
    else:
        var previous := ConfigFile.new()
        if previous.load(NOGUEIRA_PREVIOUS_PATH) == OK and (bool(previous.get_value("event", "started", false)) or bool(previous.get_value("event", "completed", false))):
            phase = "pending"
    var existed := _started.has(NOGUEIRA_ID)
    if _finished.has(NOGUEIRA_ID) or phase in ["playing", "pending", "deferred", "continued"]:
        _started[NOGUEIRA_ID] = true
    else:
        _started.erase(NOGUEIRA_ID)
    # An interrupted conversation waits for E to resume, just like the audio.
    _nogueira_phase = "ready" if phase == "playing" else phase
    if existed != _started.has(NOGUEIRA_ID):
        _save()

static func sync_nogueira_phase(phase: String) -> bool:
    _load_state()
    if _finished.has(NOGUEIRA_ID):
        return false
    var was_active := is_active(NOGUEIRA_ID)
    _nogueira_phase = phase
    if phase in ["playing", "pending", "deferred", "continued"] and not _started.has(NOGUEIRA_ID):
        _started[NOGUEIRA_ID] = true
        _save()
    return was_active != is_active(NOGUEIRA_ID)

static func nogueira_discovery_unlocked() -> bool:
    _load_state()
    return _nogueira_phase == "continued" and not _finished.has(NOGUEIRA_ID)

# Nogueira device scanner V2
