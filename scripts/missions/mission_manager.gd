extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

signal changed
signal mission_registered(mission_id: String)
signal mission_submitted(mission_id: String, reward: int)

var _missions: Dictionary = {}


func register_mission(mission: Mission) -> bool:
    if mission == null:
        return false

    if mission.mission_id.strip_edges().is_empty():
        return false

    if _missions.has(mission.mission_id):
        return false

    if mission.state != Mission.State.AVAILABLE:
        return false

    if mission.get_objective_count() == 0:
        return false

    if not mission.validate_dependencies():
        return false

    _missions[mission.mission_id] = mission

    mission.changed.connect(_on_mission_changed)

    mission_registered.emit(mission.mission_id)
    changed.emit()

    return true


func _on_mission_changed() -> void:
    changed.emit()


func get_mission(id: String) -> Mission:
    return _missions.get(id)


func get_mission_count() -> int:
    return _missions.size()


func get_all_missions() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for mission in _missions.values():
        result.append(mission.get_information())

    return result


func get_missions_by_state(
    state: Mission.State
) -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for mission in _missions.values():
        if mission.state == state:
            result.append(mission.get_information())

    return result


func get_available_missions() -> Array[Dictionary]:
    return get_missions_by_state(
        Mission.State.AVAILABLE
    )


func get_active_mission() -> Mission:
    for mission in _missions.values():
        if mission.is_active():
            return mission

        if mission.state == Mission.State.READY_TO_SUBMIT:
            return mission

    return null


func has_active_mission() -> bool:
    return get_active_mission() != null


func accept_mission(id: String) -> bool:
    if has_active_mission() or has_suspended_mission():
        return false

    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.accept()


func decline_mission(id: String) -> bool:
    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.decline()


func reconsider_mission(id: String) -> bool:
    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.reconsider()


func abandon_mission(id: String) -> bool:
    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.abandon()


func retry_mission(id: String) -> bool:
    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.retry()


func advance_objective(
    mission_id: String,
    objective_id: String,
    amount: float
) -> bool:
    var mission := get_mission(mission_id)

    if mission == null:
        return false

    if mission != get_active_mission():
        return false

    return mission.advance_objective(
        objective_id,
        amount
    )


func submit_mission(id: String) -> bool:
    var mission := get_mission(id)

    if mission == null:
        return false

    if not mission.submit():
        return false

    mission_submitted.emit(
        mission.mission_id,
        mission.reward
    )

    return true


func get_completed_missions() -> Array[Dictionary]:
    return get_missions_by_state(
        Mission.State.COMPLETED
    )


func get_suspended_mission() -> Mission:
    for mission in _missions.values():
        if mission.is_suspended():
            return mission

    return null


func has_suspended_mission() -> bool:
    return get_suspended_mission() != null


func suspend_mission(id: String) -> bool:
    if has_suspended_mission():
        return false

    var mission := get_mission(id)

    if mission == null:
        return false

    if mission != get_active_mission():
        return false

    return mission.suspend()


func resume_mission(id: String) -> bool:
    if has_active_mission():
        return false

    var mission := get_mission(id)

    if mission == null:
        return false

    return mission.resume()
