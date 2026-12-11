extends Node

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

const ContractInbox = preload(
    "res://scripts/missions/contract_inbox.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var manager := MissionManager.new()
var inbox := ContractInbox.new(manager)

var _initialized: bool = false


func _ready() -> void:
    initialize()

    manager.mission_submitted.connect(
        on_mission_submitted
    )

    hacking_service.monitoring_started.connect(
        on_monitoring_started
    )

    hacking_service.capture_completed.connect(
        on_capture_completed
    )

    inventory.inventory_changed.connect(
        on_inventory_changed
    )


func initialize() -> bool:
    if _initialized:
        return true

    _initialized = true

    print("[Missions] Mission service initialized")

    return true


func receive_initial_offer() -> bool:
    if not _initialized:
        return false

    return inbox.receive_offer(
        NightReconnaissance.create()
    )


func get_manager() -> MissionManager:
    return manager


func get_inbox() -> ContractInbox:
    return inbox


@onready var hacking_service = $"../HackingService"
@onready var drone = $"../Drone"


func _physics_process(_delta: float) -> void:
    update_rooftop_objective()


func update_rooftop_objective() -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    if not mission.can_advance_objective(
        NightReconnaissance.POSITION_DRONE
    ):
        return

    if drone.is_stored():
        return

    if not drone.can_be_collected():
        return

    if not hacking_service.is_on_rooftop():
        return

    if manager.advance_objective(
        mission.mission_id,
        NightReconnaissance.POSITION_DRONE,
        1.0
    ):
        print("[Missions] Rooftop objective completed.")


func on_monitoring_started() -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    update_rooftop_objective()

    if manager.advance_objective(
        mission.mission_id,
        NightReconnaissance.START_MONITORING,
        1.0
    ):
        print("[Missions] Monitoring objective completed.")


@onready var inventory = $"../PlayerInventory"


func on_capture_completed(filename: String) -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    if not hacking_service.operation.has_capture():
        return

    if not hacking_service.storage.has_file(filename):
        return

    if manager.advance_objective(
        mission.mission_id,
        NightReconnaissance.CAPTURE_CREDENTIAL,
        1.0
    ):
        print("[Missions] Credential objective completed.")


func on_inventory_changed() -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    if not inventory.has_drone():
        return

    if inventory.stored_drone != drone:
        return

    if not drone.is_stored():
        return

    if not hacking_service.operation.has_capture():
        return

    var filename: String = (
        hacking_service.operation.get_filename()
    )

    if not hacking_service.storage.has_file(filename):
        return

    if manager.advance_objective(
        mission.mission_id,
        NightReconnaissance.RECOVER_DRONE,
        1.0
    ):
        print("[Missions] Drone recovery objective completed.")


const CredentialTransfer = preload(
    "res://scripts/storage/credential_transfer.gd"
)

var credential_transfer := CredentialTransfer.new()


func transfer_credential(
    filesystem,
    usb_connected: bool
) -> Dictionary:
    var mission := manager.get_active_mission()

    if mission == null:
        return {"success": false, "error": "no_active_mission"}

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return {"success": false, "error": "invalid_mission"}

    if not mission.can_advance_objective(
        NightReconnaissance.TRANSFER_FILE
    ):
        return {"success": false, "error": "objective_unavailable"}

    var recovered: bool = (
        inventory.has_drone()
        and inventory.stored_drone == drone
        and drone.is_stored()
    )

    var result := credential_transfer.transfer(
        hacking_service.storage,
        hacking_service.operation,
        filesystem,
        recovered,
        usb_connected
    )

    if result.get("success", false):
        manager.advance_objective(
            mission.mission_id,
            NightReconnaissance.TRANSFER_FILE,
            1.0
        )

        print("[Missions] Transfer objective completed.")

    return result


@onready var finance_service = $"../FinanceService"


func on_mission_submitted(
    mission_id: String,
    reward: int
) -> void:
    var mission := manager.get_mission(mission_id)

    if mission == null:
        return

    if not finance_service.reward_mission(
        mission_id,
        reward,
        mission.title
    ):
        push_error("[Finance] Mission payment rejected.")
