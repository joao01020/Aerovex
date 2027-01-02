extends RefCounted

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const REQUIRED_METHODS := [
    "export_save_state",
    "validate_save_state",
    "restore_save_state"
]

var _systems: Dictionary = {}
var _busy := false
var last_error := ""
var rollback_failed := false


func register_system(
    id: String,
    target: Object,
    priority: int = 100
) -> bool:
    if _busy:
        return false

    if id.strip_edges().is_empty():
        return false

    if _systems.has(id):
        return false

    if not is_instance_valid(target):
        return false

    for method in REQUIRED_METHODS:
        if not target.has_method(method):
            return false

    for entry in _systems.values():
        if entry["target"].get_ref() == target:
            return false

    _systems[id] = {
        "target": weakref(target),
        "priority": priority
    }

    return true


func unregister_system(id: String) -> bool:
    if _busy or not _systems.has(id):
        return false

    _systems.erase(id)
    return true


func get_system_count() -> int:
    return _systems.size()


func has_system(id: String) -> bool:
    if not _systems.has(id):
        return false

    return is_instance_valid(
        _systems[id]["target"].get_ref()
    )


func get_ordered_ids() -> Array[String]:
    var ids: Array[String] = []

    for id in _systems:
        ids.append(id)

    ids.sort_custom(
        func(a: String, b: String) -> bool:
            var pa: int = _systems[a]["priority"]
            var pb: int = _systems[b]["priority"]

            if pa == pb:
                return a < b

            return pa < pb
    )

    return ids


func failure(reason: String) -> Dictionary:
    last_error = reason

    return {
        "ok": false,
        "error": reason
    }


func collect_states() -> Dictionary:
    var states: Dictionary = {}

    for id in get_ordered_ids():
        if not has_system(id):
            return failure("Unavailable system: " + id)

        var target: Object = (
            _systems[id]["target"].get_ref()
        )

        var state: Variant = target.call(
            "export_save_state"
        )

        if not state is Dictionary:
            return failure("Invalid export: " + id)

        if not Validator.is_supported(state):
            return failure("Unsupported state: " + id)

        if target.call(
            "validate_save_state",
            state.duplicate(true)
        ) != true:
            return failure("Invalid state: " + id)

        states[id] = state.duplicate(true)

    if not validate_dependencies(states):
        return failure(last_error)

    return {
        "ok": true,
        "systems": states
    }


func export_states() -> Dictionary:
    if _busy:
        return {"ok": false, "error": "Registry busy"}

    _busy = true
    last_error = ""

    var result := collect_states()

    _busy = false

    return result


func validate_states(states: Dictionary) -> bool:
    if not Validator.is_supported(states):
        last_error = "Unsupported save data"
        return false

    if states.size() != _systems.size():
        last_error = "System count mismatch"
        return false

    for id in get_ordered_ids():
        if not has_system(id):
            last_error = "Unavailable system: " + id
            return false

        if not states.has(id):
            last_error = "Missing system: " + id
            return false

        if not states[id] is Dictionary:
            last_error = "Invalid state: " + id
            return false

        var target: Object = (
            _systems[id]["target"].get_ref()
        )

        if target.call(
            "validate_save_state",
            states[id].duplicate(true)
        ) != true:
            last_error = "Validation failed: " + id
            return false

    return validate_dependencies(states)


func validate_dependencies(states: Dictionary) -> bool:
    # Optional cross-system invariants must be checked on the entire
    # candidate snapshot before any live system changes.
    for id in get_ordered_ids():
        if not has_system(id):
            last_error = "Unavailable system: " + id
            return false
        var target: Object = _systems[id]["target"].get_ref()
        if target.has_method("validate_save_dependencies"):
            if target.call(
                "validate_save_dependencies",
                states[id].duplicate(true),
                states.duplicate(true)
            ) != true:
                last_error = "Dependency validation failed: " + id
                return false
    return true


func restore_states(states: Dictionary) -> bool:
    if _busy:
        return false

    _busy = true
    last_error = ""
    rollback_failed = false

    if not validate_states(states):
        _busy = false
        return false

    var previous := collect_states()

    if not previous["ok"]:
        _busy = false
        return false

    var attempted: Array[String] = []

    for id in get_ordered_ids():
        attempted.append(id)

        if not apply_state(id, states[id]):
            last_error = "Restore failed: " + id

            # Include the failing system because it may
            # already have modified part of its state.
            attempted.reverse()

            for rollback_id in attempted:
                if not apply_state(
                    rollback_id,
                    previous["systems"][rollback_id]
                ):
                    rollback_failed = true

            _busy = false
            return false

    _busy = false
    return true


func apply_state(
    id: String,
    state: Dictionary
) -> bool:
    if not has_system(id):
        return false

    var target: Object = (
        _systems[id]["target"].get_ref()
    )

    return target.call(
        "restore_save_state",
        state.duplicate(true)
    ) == true


func is_busy() -> bool:
    return _busy
