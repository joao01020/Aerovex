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

const Mission02 = preload(
    "res://scripts/missions/contracts/mission_02.gd"
)

const SecurityIncident = preload(
    "res://scripts/surveillance/security_incident.gd"
)

signal security_incident_resolved
signal security_incident_started(camera_id: String)

const MessageService = preload(
    "res://scripts/computer/messaging/message_service.gd"
)

const SecurityIncidentMessage = preload(
    "res://scripts/missions/messages/security_incident_message.gd"
)

var message_service := MessageService.new()
var incident_sequence: int = 0

var security_incident := SecurityIncident.new()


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

    manager.changed.connect(
        synchronize_mission_usb
    )

    call_deferred("synchronize_mission_usb")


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
    if has_security_incident():
        update_security_incident()
        return

    update_rooftop_objective()
    update_mission_02(_delta)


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

    if mission.mission_id == Mission02.MISSION_ID:
        update_usb_recovery_objective()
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
        return

    if mission_id == Mission02.MISSION_ID:
        send_mission_02_completion_message(reward)


func get_security_incident() -> SecurityIncident:
    return security_incident


func has_security_incident() -> bool:
    return security_incident.is_active()


var incident_recording_id: String = ""


func get_incident_recording_id() -> String:
    return incident_recording_id


func begin_security_incident(
    camera_id: String,
    launch_position: Vector3,
    target_type: SecurityIncident.TargetType = SecurityIncident.TargetType.DRONE
) -> bool:
    if security_incident.is_active():
        return false

    if camera_id.strip_edges().is_empty():
        return false

    if not launch_position.is_finite():
        return false

    var mission := manager.get_active_mission()

    if mission == null:
        return false

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return false

    if not manager.suspend_mission(mission.mission_id):
        return false

    if not security_incident.begin(camera_id, launch_position, target_type):
        manager.resume_mission(mission.mission_id)
        return false

    incident_sequence += 1

    create_incident_recording(camera_id)

    security_incident_started.emit(camera_id)

    print("[Missions] Security incident started: ", camera_id)

    return true


const INCIDENT_RECOVERY_RADIUS: float = 10.0
const INCIDENT_LANDING_TOLERANCE: float = 2.0


func update_security_incident() -> void:
    synchronize_incident_recovery()

    var state := security_incident.get_state()

    var offset: Vector3 = (
        drone.global_position
        - security_incident.get_launch_position()
    )

    var near_launch: bool = (
        Vector2(offset.x, offset.z).length()
        <= INCIDENT_RECOVERY_RADIUS
    )

    var valid_landing_height: bool = (
        absf(offset.y) <= INCIDENT_LANDING_TOLERANCE
    )

    match state:
        SecurityIncident.State.RETURN_TO_LAUNCH:
            if not drone.is_stored() and near_launch:
                security_incident.advance(state)
                print("[Incident] Launch area reached.")

        SecurityIncident.State.LAND_AND_DISARM:
            if (
                near_launch
                and valid_landing_height
                and drone.can_be_collected()
            ):
                security_incident.advance(state)
                print("[Incident] Drone landed and disarmed.")

        SecurityIncident.State.COLLECT_DRONE:
            if (
                inventory.has_drone()
                and inventory.stored_drone == drone
                and drone.is_stored()
            ):
                security_incident.advance(state)
                print("[Incident] Drone collected.")

        SecurityIncident.State.RETURN_TO_COMPUTER:
            var desktop = get_node_or_null("../ComputerDesktop")

            if is_instance_valid(desktop) and desktop.desktop_open:
                security_incident.advance(state)
                deliver_security_incident_message()

                print("[Incident] Computer accessed.")


func get_message_service() -> MessageService:
    return message_service


func deliver_security_incident_message() -> void:
    var message := SecurityIncidentMessage.create(
        str(incident_sequence)
    )

    if not message_service.receive_message(message):
        push_warning(
            "[Messages] Incident message rejected: "
            + str(message["id"])
        )
        return

    var notifications = get_node_or_null(
        "../NotificationService"
    )

    if is_instance_valid(notifications):
        notifications.publish(
            message["id"],
            "Nova mensagem",
            "Você recebeu uma mensagem de Anônimo."
        )

    print("[Messages] Security incident message received.")


func synchronize_incident_recovery() -> void:
    if not security_incident.is_active():
        return

    var recovered: bool = (
        inventory.has_drone()
        and inventory.stored_drone == drone
        and drone.is_stored()
    )

    if not recovered:
        return

    if security_incident.get_state() == SecurityIncident.State.RETURN_TO_LAUNCH:
        if security_incident.advance(
            SecurityIncident.State.RETURN_TO_LAUNCH
        ):
            print("[Incident] Alternative recovery accepted.")

    if security_incident.get_state() == SecurityIncident.State.LAND_AND_DISARM:
        if security_incident.advance(
            SecurityIncident.State.LAND_AND_DISARM
        ):
            print("[Incident] Safe landing confirmed by collection.")

    if security_incident.get_state() == SecurityIncident.State.COLLECT_DRONE:
        if security_incident.advance(
            SecurityIncident.State.COLLECT_DRONE
        ):
            print("[Incident] Drone collected.")


func create_incident_recording(camera_id: String) -> void:
    incident_recording_id = ""

    var desktop = get_node_or_null("../ComputerDesktop")

    if not is_instance_valid(desktop):
        push_error("[CCTV] Desktop unavailable.")
        return

    var recording: Dictionary = (
        desktop.web_runtime.recordings.create_motion_recording(
            camera_id
        )
    )

    if recording.is_empty():
        push_error("[CCTV] Recording creation failed.")
        return

    incident_recording_id = str(recording["id"])

    var storage = desktop.web_runtime.recordings

    if not storage.recording_removed.is_connected(
        on_incident_recording_removed
    ):
        storage.recording_removed.connect(
            on_incident_recording_removed,
            CONNECT_DEFERRED
        )

    print(
        "[CCTV] Motion recording created: ",
        recording["filename"],
        " | Camera: ",
        camera_id
    )


func on_incident_recording_removed(
    camera_id: String,
    recording_id: String
) -> void:
    if not security_incident.is_active():
        return

    if security_incident.get_state() != SecurityIncident.State.REMOVE_EVIDENCE:
        return

    if camera_id != security_incident.get_camera_id():
        return

    if recording_id != incident_recording_id:
        return

    var desktop = get_node_or_null("../ComputerDesktop")

    if not is_instance_valid(desktop):
        return

    if desktop.web_runtime.recordings.has_recording(
        recording_id
    ):
        return

    if not manager.resume_mission(
        NightReconnaissance.MISSION_ID
    ):
        push_error("[Incident] Mission resume failed.")
        return

    if not security_incident.resolve():
        manager.suspend_mission(
            NightReconnaissance.MISSION_ID
        )
        push_error("[Incident] Resolution failed.")
        return

    incident_recording_id = ""

    security_incident_resolved.emit()

    deliver_incident_resolution_message()

    print("[Incident] Evidence removal confirmed.")
    print("[Incident] Security incident resolved.")
    print("[Missions] Original mission resumed.")


func deliver_incident_resolution_message() -> void:
    var message := {
        "id": "security-resolution:" + str(incident_sequence),
        "sender": "Anônimo",
        "subject": "Operação restabelecida",
        "body": (
            "Recebemos a confirmação de que a gravação "
            + "foi removida do sistema de vigilância.\n\n"
            + "Podemos continuar a operação. "
            + "Retome os objetivos do contrato anterior "
            + "e evite ser identificado novamente."
        ),
        "link": ""
    }

    if not message_service.receive_message(message):
        push_warning("[Messages] Resolution message rejected.")
        return

    var notifications = get_node_or_null(
        "../NotificationService"
    )

    if is_instance_valid(notifications):
        notifications.publish(
            message["id"],
            "Nova mensagem",
            "Você recebeu uma mensagem de Anônimo."
        )

    print("[Messages] Incident resolution message delivered.")


func receive_second_offer() -> bool:
    if not _initialized:
        return false

    if inbox.has_offer(Mission02.MISSION_ID):
        return false

    var previous := manager.get_mission(
        NightReconnaissance.MISSION_ID
    )

    if previous == null:
        return false

    if previous.state != previous.State.COMPLETED:
        return false

    if not finance_service.has_received_reward(
        NightReconnaissance.MISSION_ID
    ):
        return false

    if not inbox.receive_offer(Mission02.create()):
        return false

    print("[Missions] Second contract offer delivered.")

    return true


func update_usb_recovery_objective() -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != Mission02.MISSION_ID:
        return

    if not inventory.has_mission_item("mission_02_usb"):
        return

    if manager.advance_objective(
        Mission02.MISSION_ID,
        Mission02.RECOVER_USB,
        1.0
    ):
        print("[Missions] USB recovery objective completed.")


func synchronize_mission_usb() -> void:
    var station := get_node_or_null("../SubwayStation")

    if not is_instance_valid(station):
        return

    var mission := manager.get_active_mission()

    var available: bool = (
        mission != null
        and mission.mission_id == Mission02.MISSION_ID
        and mission.can_advance_objective(Mission02.RECOVER_USB)
        and not inventory.has_mission_item("mission_02_usb")
    )

    station.set_mission_usb_available(available)


var mission_02_search_time: float = 0.0
var mission_02_hint_sent: bool = false


func update_mission_02(delta: float) -> void:
    var mission := manager.get_active_mission()

    if mission == null:
        return

    if mission.mission_id != Mission02.MISSION_ID:
        return

    var station := get_node_or_null("../SubwayStation")
    var character := get_node_or_null("../Player") as Node3D

    if station == null or character == null:
        return

    if not station.contains_player_position(
        character.global_position
    ):
        return

    if mission.can_advance_objective(Mission02.REACH_STATION):
        manager.advance_objective(
            Mission02.MISSION_ID,
            Mission02.REACH_STATION,
            1.0
        )

        print("[Mission02] Station reached.")

    if not mission.can_advance_objective(Mission02.RECOVER_USB):
        return

    if inventory.has_mission_item("mission_02_usb"):
        return

    if mission_02_hint_sent:
        return

    mission_02_search_time += delta

    if mission_02_search_time < Mission02.HINT_DELAY:
        return

    var message_id := "mission-02:location-update"

    if message_service.receive_message({
        "id": message_id,
        "sender": "Anônimo",
        "subject": "Atualização",
        "body": Mission02.HINT_MESSAGE
    }):
        mission_02_hint_sent = true

        print("[Mission02] Location hint delivered.")
    elif not message_service.get_message(message_id).is_empty():
        mission_02_hint_sent = true


func send_mission_02_completion_message(reward: int) -> void:
    message_service.receive_message({
        "id": "mission-02:completed",
        "sender": "Anônimo",
        "subject": "Serviço concluído",
        "body": (
            "Recebi o arquivo. Tudo conforme combinado.\n\n"
            + "O pagamento de "
            + finance_service.format_btc(reward)
            + " já foi enviado.\n\n"
            + "Agradeço pelo profissionalismo e pela discrição. "
            + "Entrarei em contato quando tiver outro serviço."
        )
    })

    print("[Mission02] Completion message delivered.")


const MissionUSBTransfer = preload(
    "res://scripts/storage/mission_usb_transfer.gd"
)

var mission_usb_transfer := MissionUSBTransfer.new()


func transfer_mission_usb(
    filesystem,
    usb_connected: bool
) -> Dictionary:
    var mission := manager.get_active_mission()

    if mission == null:
        return {"success": false, "error": "no_active_mission"}

    if mission.mission_id != Mission02.MISSION_ID:
        return {"success": false, "error": "invalid_mission"}

    if not mission.can_advance_objective(
        Mission02.TRANSFER_FILE
    ):
        return {
            "success": false,
            "error": "objective_unavailable"
        }

    var result := mission_usb_transfer.transfer(
        filesystem,
        inventory.has_mission_item("mission_02_usb"),
        usb_connected
    )

    if result.get("success", false):
        if manager.advance_objective(
            Mission02.MISSION_ID,
            Mission02.TRANSFER_FILE,
            1.0
        ):
            print("[Mission02] USB transfer completed.")
        else:
            filesystem.remove_protected_file(result["path"])

            return {
                "success": false,
                "error": "objective_update_failed"
            }

    return result
