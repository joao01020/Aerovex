extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

signal changed
signal offer_received(mission_id: String)
signal offer_accepted(mission_id: String)
signal offer_declined(mission_id: String)

enum OfferState {
    PENDING,
    ACCEPTED,
    DECLINED
}

var _manager: MissionManager
var _offers: Dictionary = {}


func _init(manager: MissionManager) -> void:
    _manager = manager


func receive_offer(mission: Mission) -> bool:
    if mission == null:
        return false

    if _offers.has(mission.mission_id):
        return false

    if mission.state != Mission.State.AVAILABLE:
        return false

    if mission.get_objective_count() == 0:
        return false

    if not mission.validate_dependencies():
        return false

    if _manager.get_mission(mission.mission_id) != null:
        return false

    _offers[mission.mission_id] = {
        "mission": mission,
        "state": OfferState.PENDING
    }

    offer_received.emit(mission.mission_id)
    changed.emit()

    return true


func has_offer(id: String) -> bool:
    return _offers.has(id)


func get_pending_count() -> int:
    var count: int = 0

    for offer in _offers.values():
        if offer["state"] == OfferState.PENDING:
            count += 1

    return count


func get_offer(id: String) -> Dictionary:
    if not _offers.has(id):
        return {}

    var offer: Dictionary = _offers[id]
    var mission: Mission = offer["mission"]

    return {
        "id": mission.mission_id,
        "title": mission.title,
        "description": mission.description,
        "summary": mission.summary,
        "contractor": mission.contractor,
        "reward": mission.reward,
        "state": offer["state"]
    }


func get_all_offers() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for id in _offers:
        result.append(get_offer(id))

    return result


func get_pending_offers() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for id in _offers:
        if _offers[id]["state"] == OfferState.PENDING:
            result.append(get_offer(id))

    return result


func accept_offer(id: String) -> bool:
    if not _offers.has(id):
        return false

    var offer: Dictionary = _offers[id]

    if offer["state"] != OfferState.PENDING:
        return false

    if _manager.has_active_mission():
        return false

    var mission: Mission = offer["mission"]

    var registered := _manager.get_mission(id)

    if registered == null:
        if not _manager.register_mission(mission):
            return false
    elif registered != mission:
        return false

    if not _manager.accept_mission(id):
        return false

    offer["state"] = OfferState.ACCEPTED

    offer_accepted.emit(id)
    changed.emit()

    return true


func decline_offer(id: String) -> bool:
    if not _offers.has(id):
        return false

    var offer: Dictionary = _offers[id]

    if offer["state"] != OfferState.PENDING:
        return false

    offer["state"] = OfferState.DECLINED

    offer_declined.emit(id)
    changed.emit()

    return true
