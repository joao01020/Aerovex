extends Node

const INITIAL_DELAY: float = 15.0

@onready var mission_service = $"../MissionService"


func _ready() -> void:
    await get_tree().create_timer(
        INITIAL_DELAY, false
    ).timeout

    deliver_initial_offer()


func deliver_initial_offer() -> bool:
    if mission_service.receive_initial_offer():
        print("[Missions] Initial contract offer delivered")
        return true

    return false
