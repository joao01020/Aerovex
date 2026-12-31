extends Node
## Central, event-driven story progression. Does not connect to real networks,
## transfer money, run a second game clock or perform NPC/world actions itself.
const Rules = preload("res://scripts/progression/decision_rules.gd")
const MAX_GAME_MINUTE := 2147480000

signal decision_recorded(entry: Dictionary)
signal outcome_resolved(entry: Dictionary)
signal consequences_available
signal state_restored

var _axes: Dictionary = Rules.AXES.duplicate()
var _trust: Dictionary = {}
var _decisions: Dictionary = {}
var _pending: Dictionary = {}
var _game_minute: int = 0


func reset() -> void:
    _axes = Rules.AXES.duplicate()
    _trust.clear()
    _decisions.clear()
    _pending.clear()
    _game_minute = 0
    state_restored.emit()


func _valid_id(value: String) -> bool:
    return not value.is_empty() and value.length() <= 160 and value == value.strip_edges()


func _result(success: bool, error: String = "", duplicate: bool = false) -> Dictionary:
    return {"success": success, "error": error, "duplicate": duplicate}


func get_metrics() -> Dictionary:
    return _axes.duplicate()


func get_trust(actor_id: String) -> int:
    return int(_trust.get(actor_id, 0))


func get_decision(decision_id: String) -> Dictionary:
    return _decisions.get(decision_id, {}).duplicate(true)


func get_history() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for entry in _decisions.values():
        result.append(entry.duplicate(true))
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if a["minute"] == b["minute"]:
            return str(a["id"]) < str(b["id"])
        return int(a["minute"]) < int(b["minute"])
    )
    return result


func get_game_minute() -> int:
    return _game_minute


func record_decision(decision_id: String, case_id: String, actor_id: String, action: String, game_minute: int) -> Dictionary:
    if not _valid_id(decision_id) or not _valid_id(case_id) or not _valid_id(actor_id):
        return _result(false, "Identificador inválido.")
    var rule := Rules.action_rule(action)
    if rule.is_empty():
        return _result(false, "Ação desconhecida.")
    if _decisions.has(decision_id):
        var old: Dictionary = _decisions[decision_id]
        if old["case_id"] == case_id and old["actor_id"] == actor_id and old["action"] == action:
            return _result(true, "", true)
        return _result(false, "Identificador já utilizado por outra decisão.")
    if game_minute < _game_minute or game_minute > MAX_GAME_MINUTE:
        return _result(false, "Minuto do mundo inválido.")
    var entry := {
        "id": decision_id, "case_id": case_id, "actor_id": actor_id,
        "action": action, "minute": game_minute,
        "outcome": "", "outcome_minute": -1
    }
    _decisions[decision_id] = entry
    _apply(rule, actor_id)
    _schedule(entry, rule, "decision", game_minute)
    _advance_clock(game_minute)
    decision_recorded.emit(entry.duplicate(true))
    return _result(true)


func resolve_outcome(decision_id: String, outcome: String, game_minute: int) -> Dictionary:
    if not _decisions.has(decision_id):
        return _result(false, "Decisão não registrada.")
    var entry: Dictionary = _decisions[decision_id]
    var rule := Rules.outcome_rule(str(entry["action"]), outcome)
    if rule.is_empty():
        return _result(false, "Desfecho incompatível.")
    if not str(entry["outcome"]).is_empty():
        if entry["outcome"] == outcome:
            return _result(true, "", true)
        return _result(false, "Desfecho já registrado.")
    if game_minute < _game_minute or game_minute > MAX_GAME_MINUTE:
        return _result(false, "Minuto do mundo inválido.")
    entry["outcome"] = outcome
    entry["outcome_minute"] = game_minute
    _apply(rule, str(entry["actor_id"]))
    _schedule(entry, rule, "outcome", game_minute)
    _advance_clock(game_minute)
    outcome_resolved.emit(entry.duplicate(true))
    return _result(true)


func _apply(rule: Dictionary, actor_id: String) -> void:
    for metric in rule.get("axes", {}):
        _axes[metric] = clampi(int(_axes[metric]) + int(rule["axes"][metric]), 0, 100)
    var change := int(rule.get("trust", 0))
    if change != 0:
        _trust[actor_id] = clampi(get_trust(actor_id) + change, -100, 100)


func _schedule(entry: Dictionary, rule: Dictionary, phase: String, minute: int) -> void:
    var events: Array = rule.get("events", [])
    for i in events.size():
        var item: Dictionary = events[i]
        var event_id := "%s:%s:%d" % [entry["id"], phase, i]
        _pending[event_id] = {
            "id": event_id, "decision_id": entry["id"], "case_id": entry["case_id"],
            "actor_id": entry["actor_id"], "kind": item["kind"],
            "due_minute": minute + int(item["delay"])
        }


func advance_to(game_minute: int) -> bool:
    if game_minute < _game_minute or game_minute > MAX_GAME_MINUTE:
        return false
    _advance_clock(game_minute)
    return true


func _advance_clock(game_minute: int) -> void:
    if game_minute == _game_minute:
        return
    var previous := _game_minute
    _game_minute = game_minute
    for event in _pending.values():
        if int(event["due_minute"]) > previous and int(event["due_minute"]) <= _game_minute:
            consequences_available.emit()
            return


func get_due_consequences() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for event in _pending.values():
        if int(event["due_minute"]) <= _game_minute:
            result.append(event.duplicate(true))
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if a["due_minute"] == b["due_minute"]:
            return str(a["id"]) < str(b["id"])
        return int(a["due_minute"]) < int(b["due_minute"])
    )
    return result


func acknowledge_consequence(event_id: String) -> bool:
    if not _pending.has(event_id) or int(_pending[event_id]["due_minute"]) > _game_minute:
        return false
    _pending.erase(event_id)
    return true


func export_state() -> Dictionary:
    return {
        "version": Rules.VERSION, "game_minute": _game_minute,
        "metrics": _axes.duplicate(), "trust": _trust.duplicate(),
        "decisions": _decisions.duplicate(true), "pending": _pending.duplicate(true)
    }


# Validates snapshots (including JSON numeric representation) before replacing state.
func _integer(value: Variant, minimum: int, maximum: int) -> bool:
    if not (value is int or value is float):
        return false
    if value is float and (not is_finite(value) or value != floor(value)):
        return false
    return value >= minimum and value <= maximum


func import_state(snapshot: Dictionary) -> bool:
    if snapshot.get("version") != Rules.VERSION or not _integer(snapshot.get("game_minute"), 0, MAX_GAME_MINUTE):
        return false
    for key in ["metrics", "trust", "decisions", "pending"]:
        if not snapshot.get(key) is Dictionary:
            return false
    var minute := int(snapshot["game_minute"])
    var metrics: Dictionary = snapshot["metrics"]
    var trust: Dictionary = snapshot["trust"]
    var decisions: Dictionary = snapshot["decisions"]
    var pending: Dictionary = snapshot["pending"]
    if metrics.size() != Rules.AXES.size():
        return false
    for key in Rules.AXES:
        if not _integer(metrics.get(key), 0, 100):
            return false
    for key in trust:
        if not key is String or not _valid_id(key) or not _integer(trust[key], -100, 100):
            return false
    for key in decisions:
        if not key is String or not _valid_id(key) or not decisions[key] is Dictionary:
            return false
        var entry: Dictionary = decisions[key]
        if entry.get("id") != key:
            return false
        for field in ["case_id", "actor_id", "action", "outcome"]:
            if not entry.get(field) is String:
                return false
        if not _valid_id(entry["case_id"]) or not _valid_id(entry["actor_id"]):
            return false
        if Rules.action_rule(entry["action"]).is_empty() or not _integer(entry.get("minute"), 0, minute):
            return false
        if str(entry["outcome"]).is_empty():
            if entry.get("outcome_minute") != -1:
                return false
        elif Rules.outcome_rule(entry["action"], entry["outcome"]).is_empty() or not _integer(entry.get("outcome_minute"), int(entry["minute"]), minute):
            return false
    # Verify each pending item was generated by a declared decision or outcome.
    var allowed: Dictionary = {}
    for entry in decisions.values():
        for phase in ["decision", "outcome"]:
            if phase == "outcome" and str(entry["outcome"]).is_empty():
                continue
            var rule: Dictionary = Rules.action_rule(entry["action"]) if phase == "decision" else Rules.outcome_rule(entry["action"], entry["outcome"])
            var events: Array = rule.get("events", [])
            var base := int(entry["minute"] if phase == "decision" else entry["outcome_minute"])
            for i in events.size():
                var event_id := "%s:%s:%d" % [entry["id"], phase, i]
                allowed[event_id] = {"id": event_id, "decision_id": entry["id"], "case_id": entry["case_id"], "actor_id": entry["actor_id"], "kind": events[i]["kind"], "due_minute": base + int(events[i]["delay"])}
    for key in pending:
        if not allowed.has(key) or not pending[key] is Dictionary:
            return false
        var event: Dictionary = pending[key]
        if event.size() != allowed[key].size():
            return false
        for field in allowed[key]:
            if event.get(field) != allowed[key][field]:
                return false
    _axes = metrics.duplicate(true)
    for key in _axes:
        _axes[key] = int(_axes[key])
    _trust = trust.duplicate(true)
    for key in _trust:
        _trust[key] = int(_trust[key])
    _decisions = decisions.duplicate(true)
    _pending = pending.duplicate(true)
    _game_minute = minute
    state_restored.emit()
    return true
