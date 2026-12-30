extends RefCounted

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

signal state_changed(value: int)
signal objective_updated(objective_id: String)
signal changed

enum State {
    AVAILABLE,
    ACCEPTED,
    IN_PROGRESS,
    READY_TO_SUBMIT,
    COMPLETED,
    DECLINED,
    ABANDONED,
    SUSPENDED
}

var mission_id: String
var title: String
var description: String
var summary: String
var contractor: String
var reward: int

var state: State = State.AVAILABLE
var _state_before_suspension: State = State.AVAILABLE

var objectives: Dictionary = {}


func _init(
    id: String,
    mission_title: String,
    mission_description: String,
    mission_contractor: String,
    mission_reward: int,
    mission_summary: String = ""
) -> void:
    mission_id = id
    title = mission_title
    description = mission_description
    summary = mission_summary if not mission_summary.is_empty() else description
    contractor = mission_contractor
    reward = maxi(mission_reward, 0)


func set_state(value: State) -> void:
    if state == value:
        return

    state = value

    state_changed.emit(state)
    changed.emit()


func add_objective(objective: MissionObjective) -> bool:
    if state != State.AVAILABLE:
        return false

    if objective == null:
        return false

    if objective.objective_id.is_empty():
        return false

    if objectives.has(objective.objective_id):
        return false

    if objective.progress != 0.0:
        return false

    objectives[objective.objective_id] = objective

    changed.emit()

    return true


func get_objective(id: String) -> MissionObjective:
    return objectives.get(id)


func validate_dependencies() -> bool:
    var resolved: Dictionary = {}

    while resolved.size() < objectives.size():
        var previous_size := resolved.size()

        for id in objectives:
            if resolved.has(id):
                continue

            var objective: MissionObjective = objectives[id]
            var valid := true

            for dependency in objective.dependencies:
                if not objectives.has(dependency):
                    return false

                if not resolved.has(dependency):
                    valid = false
                    break

            if valid:
                resolved[id] = true

        if resolved.size() == previous_size:
            return false

    return true


func accept() -> bool:
    if state != State.AVAILABLE:
        return false

    if objectives.is_empty():
        return false

    if not validate_dependencies():
        return false

    set_state(State.ACCEPTED)

    return true


func decline() -> bool:
    if state != State.AVAILABLE:
        return false

    set_state(State.DECLINED)

    return true


func reconsider() -> bool:
    if state != State.DECLINED:
        return false

    set_state(State.AVAILABLE)

    return true


func is_active() -> bool:
    return (
        state == State.ACCEPTED
        or state == State.IN_PROGRESS
    )


func abandon() -> bool:
    if not is_active() and state != State.READY_TO_SUBMIT:
        return false

    set_state(State.ABANDONED)

    return true


func retry() -> bool:
    if state != State.ABANDONED:
        return false

    for objective in objectives.values():
        objective.reset()

    set_state(State.AVAILABLE)

    return true


func can_advance_objective(id: String) -> bool:
    if not is_active():
        return false

    var objective := get_objective(id)

    if objective == null:
        return false

    if objective.is_completed():
        return false

    for dependency in objective.dependencies:
        var required := get_objective(dependency)

        if required == null:
            return false

        if not required.is_completed():
            return false

    return true


func advance_objective(
    id: String,
    amount: float
) -> bool:
    if not can_advance_objective(id):
        return false

    var objective := get_objective(id)

    if not objective.advance(amount):
        return false

    if are_all_objectives_completed():
        set_state(State.READY_TO_SUBMIT)
    elif state == State.ACCEPTED:
        set_state(State.IN_PROGRESS)

    objective_updated.emit(id)
    changed.emit()

    return true


func get_completed_count() -> int:
    var count: int = 0

    for objective in objectives.values():
        if objective.is_completed():
            count += 1

    return count


func get_objective_count() -> int:
    return objectives.size()


func are_all_objectives_completed() -> bool:
    if objectives.is_empty():
        return false

    return get_completed_count() == objectives.size()


func get_progress_ratio() -> float:
    if objectives.is_empty():
        return 0.0

    var total: float = 0.0

    for objective in objectives.values():
        total += objective.get_progress_ratio()

    return total / float(objectives.size())


func submit() -> bool:
    if state != State.READY_TO_SUBMIT:
        return false

    if not are_all_objectives_completed():
        return false

    set_state(State.COMPLETED)

    return true


func get_information() -> Dictionary:
    var objective_list: Array[Dictionary] = []

    for objective in objectives.values():
        objective_list.append(
            objective.get_information()
        )

    return {
        "id": mission_id,
        "title": title,
        "description": description,
        "summary": summary,
        "contractor": contractor,
        "reward": reward,
        "state": state,
        "progress": get_progress_ratio(),
        "completed_count": get_completed_count(),
        "objective_count": get_objective_count(),
        "objectives": objective_list
    }


func suspend() -> bool:
    if not is_active() and state != State.READY_TO_SUBMIT:
        return false

    _state_before_suspension = state

    set_state(State.SUSPENDED)

    return true


func resume() -> bool:
    if state != State.SUSPENDED:
        return false

    var previous_state := _state_before_suspension

    _state_before_suspension = State.AVAILABLE

    set_state(previous_state)

    return true


func is_suspended() -> bool:
    return state == State.SUSPENDED
