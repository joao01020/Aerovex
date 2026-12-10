extends Node

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var manager := MissionManager.new()

var _initialized: bool = false


func _ready() -> void:
    initialize()


func initialize() -> bool:
    if _initialized:
        return true

    if not manager.register_mission(
        NightReconnaissance.create()
    ):
        push_error("[Missions] Contract registration failed")
        return false

    _initialized = true

    print("[Missions] Mission service initialized")
    print("[Missions] Registered contracts: ",
        manager.get_mission_count()
    )

    return true


func get_manager() -> MissionManager:
    return manager
