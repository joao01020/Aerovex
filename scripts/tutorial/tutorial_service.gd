extends Node

const Mission02Tutorial = preload(
    "res://scripts/tutorial/mission_02_tutorial.gd"
)

const Mission02Contract = preload(
    "res://scripts/missions/contracts/mission_02.gd"
)

const MissionUSBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

signal step_changed(step: int)

enum Step {
    ACCESS_COMPUTER,
    CHECK_MESSAGES,
    REVIEW_CONTRACT,
    EXIT_COMPUTER,
    COLLECT_DRONE,
    REACH_LAUNCH_AREA,
    OPEN_INVENTORY,
    SELECT_DRONE,
    CLOSE_INVENTORY,
    DEPLOY_DRONE,
    CONTROL_DRONE,
    ARM_MOTORS,
    TAKEOFF,
    MOVE_DRONE,
    ROTATE_DRONE,
    CONTROL_ALTITUDE,
    SWITCH_CAMERA,
    SURVEILLANCE_AWARENESS,
    DETECTION_CONSEQUENCES,
    NAVIGATE,
    POSITION_ABOVE_ROOF,
    LAND_ON_ROOF,
    DISARM_MOTORS,
    SCAN_NETWORKS,
    OPEN_TERMINAL,
    LAUNCH_PROGRAM,
    START_MONITORING,
    EXIT_DRONE,
    SLEEP_AT_HOME,
    RETURN_TO_LAUNCH_AREA,
    RECONNECT_DRONE,
    CHECK_CAPTURE,
    CLOSE_CAPTURE_TERMINAL,
    RECOVERY_ARM_MOTORS,
    RECOVERY_TAKEOFF,
    RECOVERY_NAVIGATE,
    RECOVERY_LAND,
    RECOVERY_DISARM,
    RECOVERY_EXIT_DRONE,
    RECOVERY_COLLECT_DRONE,
    RETURN_TO_COMPUTER,
    OPEN_DEVICES,
    CONNECT_DRONE,
    TRANSFER_CAPTURE,
    OPEN_CONTRACTS,
    SUBMIT_CONTRACT,
    CHECK_PAYMENT,
    CHECK_MARKET,
    OPEN_EXCHANGE,
    CONVERT_BITCOIN,
    CHECK_BANK,
    COMPLETED
}

const LAUNCH_OFFSET := Vector3(7.5, 0, 0)
const LAUNCH_RADIUS: float = 2.0
const RECOVERY_RADIUS: float = 10.0

const TAKEOFF_HEIGHT: float = 1.0
const MOVEMENT_DISTANCE: float = 2.0
const ROTATION_ANGLE: float = 30.0
const ALTITUDE_DISTANCE: float = 1.0
const SECURITY_INSTRUCTION_DURATION: float = 6.0

var reference_position: Vector3 = Vector3.ZERO
var reference_heading: float = 0.0
var altitude_climbed: bool = false
var peak_altitude: float = 0.0
var security_instruction_elapsed: float = 0.0

# Residence measures 10 x 8 meters in local coordinates.
# A margin and consecutive checks avoid dismissing the hint at the door.
const INTRO_EXIT_HALF_WIDTH := 5.5
const INTRO_EXIT_HALF_DEPTH := 4.5
const INTRO_EXIT_CHECK_INTERVAL := 0.5
const INTRO_EXIT_CONFIRM_CHECKS := 3

var intro_exploration_hidden := false
var intro_exit_timer: Timer
var intro_outside_checks := 0

var radio_intro_pending := false
var radio_intro_done := false
var current_step: Step = Step.ACCESS_COMPUTER
var offer_visible: bool = false
var messages_opened: bool = false


func is_exploration_intro_hidden() -> bool:
    return current_step == Step.ACCESS_COMPUTER and intro_exploration_hidden


func _sync_intro_exit_timer(_step: int) -> void:
    # Only monitor departure during the initial computer instruction.
    # The radio keeps its own lifecycle; no new checks while it is playing.
    if current_step != Step.ACCESS_COMPUTER or radio_intro_pending or intro_exploration_hidden:
        _stop_intro_exit_timer()
        return

    if DisplayServer.get_name() == "headless" or "--benchmark-auto" in OS.get_cmdline_user_args():
        return

    if not is_instance_valid(intro_exit_timer):
        intro_exit_timer = Timer.new()
        intro_exit_timer.name = "IntroExitTimer"
        intro_exit_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
        intro_exit_timer.wait_time = INTRO_EXIT_CHECK_INTERVAL
        intro_exit_timer.timeout.connect(_check_intro_exit)
        add_child(intro_exit_timer)
        intro_exit_timer.start()


func _stop_intro_exit_timer() -> void:
    intro_outside_checks = 0
    if is_instance_valid(intro_exit_timer):
        intro_exit_timer.stop()
        intro_exit_timer.queue_free()
        intro_exit_timer = null


func _check_intro_exit() -> void:
    if current_step != Step.ACCESS_COMPUTER or radio_intro_pending or intro_exploration_hidden:
        _stop_intro_exit_timer()
        return

    if not is_instance_valid(player) or not is_instance_valid(residence):
        intro_outside_checks = 0
        return

    # Use the actual player, not the drone or an active cinematic camera.
    var local := residence.to_local(player.global_position)
    var outside := (
        absf(local.x) > INTRO_EXIT_HALF_WIDTH
        or absf(local.z) > INTRO_EXIT_HALF_DEPTH
        or local.y > 3.8
        or local.y < -1.0
    )

    if not outside:
        intro_outside_checks = 0
        return

    intro_outside_checks += 1
    if intro_outside_checks < INTRO_EXIT_CONFIRM_CHECKS:
        return

    # Do not change the mission/tutorial step: the PC remains available.
    intro_exploration_hidden = true
    _stop_intro_exit_timer()
    step_changed.emit(current_step)
    print("[Tutorial] Free exploration selected; computer remains available.")

    var notifications := get_node_or_null("../NotificationService")
    if is_instance_valid(notifications):
        notifications.call(
            "publish",
            "free-exploration:welcome",
            "Exploração livre",
            "Explore a cidade livremente. Inicie as missões no computador da sua residência quando quiser."
        )


# Optional guidance state is independent from MissionManager and its objectives.
const TutorialPreferences = preload("res://scripts/tutorial/tutorial_preferences.gd")
const IndependentFlightGuide = preload("res://scripts/tutorial/independent_flight_guide.gd")
var preferences := TutorialPreferences.new()
var flight_guide := IndependentFlightGuide.new()
var drone_used_this_session := false
var optional_guidance_enabled := true
var mission_guidance_previously_completed := false

func _initialize_optional_guidance() -> void:
    optional_guidance_enabled = (
        DisplayServer.get_name() != "headless"
        and "--benchmark-auto" not in OS.get_cmdline_user_args()
    )
    preferences.persistence_enabled = optional_guidance_enabled
    preferences.load_preferences()
    mission_guidance_previously_completed = preferences.mission == "completed"
    flight_guide.completed.connect(_on_flight_guide_completed)
    if controls.has_signal("drone_mode_entered"):
        controls.connect("drone_mode_entered", _on_drone_mode_entered)
    if controls.has_signal("drone_mode_exited"):
        controls.connect("drone_mode_exited", flight_guide.drone_exited)
    if mission_service.has_method("get_manager"):
        mission_service.get_manager().mission_submitted.connect(_on_guided_mission_submitted)

func _on_drone_mode_entered() -> void:
    drone_used_this_session = true
    if optional_guidance_enabled and preferences.flight not in ["skipped", "completed"] and not flight_guide.active:
        preferences.set_choice("flight", "seen")
        flight_guide.start()

func has_flight_guidance() -> bool:
    # During a guided recovery, mission instructions take precedence.
    # The independent tutorial is paused, not completed or discarded.
    if (
        current_step >= Step.RETURN_TO_LAUNCH_AREA
        and current_step <= Step.RETURN_TO_COMPUTER
        and not is_mission_guidance_hidden()
    ):
        return false
    return (
        flight_guide.active and controls.current_mode == controls.ControlMode.DRONE
        and not drone.is_stored() and drone.controls_enabled
    )

func get_flight_instruction() -> Dictionary:
    return flight_guide.instruction()

func skip_flight_guidance() -> void:
    if not flight_guide.active:
        return
    flight_guide.active = false
    preferences.set_choice("flight", "skipped")
    print("[Tutorial] Flight instructions skipped")

func _on_flight_guide_completed() -> void:
    preferences.set_choice("flight", "completed")
    print("[Tutorial] Independent flight training completed")

func is_mission_guidance_hidden() -> bool:
    return (
        current_step != Step.ACCESS_COMPUTER
        and (preferences.mission == "skipped"
            or (mission_guidance_previously_completed and current_step != Step.COMPLETED))
    )

func get_guidance_step() -> int:
    # UI only; get_current_step still exposes the mission progression.
    return -1 if is_mission_guidance_hidden() else int(current_step)

func skip_mission_guidance() -> void:
    if current_step == Step.ACCESS_COMPUTER or preferences.mission == "skipped":
        return
    preferences.set_choice("mission", "skipped")
    step_changed.emit(current_step)
    _finish_skipped_mission_if_paid()
    print("[Tutorial] Mission instructions skipped; objectives unchanged")

func _on_guided_mission_submitted(mission_id: String, _reward: int) -> void:
    if mission_id == NightReconnaissance.MISSION_ID:
        _finish_skipped_mission_if_paid()

func _finish_skipped_mission_if_paid() -> void:
    if not is_mission_guidance_hidden() or current_step == Step.COMPLETED:
        return
    if not mission_service.has_method("get_manager"):
        return
    var mission = mission_service.get_manager().get_mission(NightReconnaissance.MISSION_ID)
    if mission == null or mission.state != mission.State.COMPLETED:
        return
    if not finance_service.has_received_reward(NightReconnaissance.MISSION_ID):
        return
    if advance_to(Step.COMPLETED):
        mission_service.receive_second_offer()



func get_current_step() -> Step:
    return current_step


func is_completed() -> bool:
    return current_step == Step.COMPLETED


func advance_to(step: Step) -> bool:
    if mission_service.has_security_incident():
        return false

    if step <= current_step:
        return false

    current_step = step
    security_instruction_elapsed = 0.0
    step_changed.emit(current_step)

    return true


func _setup_radio_intro() -> void:
    # A deferred residence build may create the radio after this service.
    var broadcast := get_tree().get_first_node_in_group("bedroom_radio_intro_source")
    if not is_instance_valid(broadcast) and is_instance_valid(residence):
        broadcast = residence.find_child("CityNewsBroadcast", true, false)

    if is_instance_valid(broadcast):
        register_radio_intro(broadcast)


func register_radio_intro(broadcast: Node) -> void:
    if current_step != Step.ACCESS_COMPUTER or radio_intro_done or radio_intro_pending:
        return
    if not is_instance_valid(broadcast) or broadcast.is_queued_for_deletion():
        return
    if not broadcast.has_signal("radio_intro_dismissed"):
        return
    if not bool(broadcast.get("radio_enabled")):
        return

    radio_intro_pending = true
    broadcast.connect("radio_intro_dismissed", _complete_radio_intro, CONNECT_ONE_SHOT)
    broadcast.tree_exiting.connect(_complete_radio_intro, CONNECT_ONE_SHOT)

    # Refresh the already-created HUD as soon as the radio registers.
    step_changed.emit(current_step)
    print("[RadioTutorial] Initial radio instruction activated")


func _complete_radio_intro() -> void:
    if not radio_intro_pending:
        return

    radio_intro_pending = false
    radio_intro_done = true
    print("[RadioTutorial] Computer instruction activated")

    if is_inside_tree() and not is_queued_for_deletion() and current_step == Step.ACCESS_COMPUTER:
        step_changed.emit(current_step)


func on_computer_opened() -> void:
    if current_step == Step.ACCESS_COMPUTER:
        # The radio intro guides the player but never locks the computer.
        _complete_radio_intro()
        if preferences.mission == "new":
            preferences.set_choice("mission", "seen")
        advance_to(Step.CHECK_MESSAGES)


func on_messages_opened() -> void:
    messages_opened = true

    if current_step == Step.CHECK_MESSAGES:
        advance_to(Step.REVIEW_CONTRACT)
    elif current_step == Step.REVIEW_CONTRACT:
        step_changed.emit(current_step)


func on_offer_visibility_changed(visible: bool) -> void:
    offer_visible = visible

    if current_step == Step.CHECK_MESSAGES and visible:
        advance_to(Step.REVIEW_CONTRACT)
    elif current_step == Step.REVIEW_CONTRACT:
        step_changed.emit(current_step)


func on_contract_accepted() -> void:
    if current_step < Step.EXIT_COMPUTER:
        advance_to(Step.EXIT_COMPUTER)


func on_computer_closed() -> void:
    if current_step == Step.EXIT_COMPUTER:
        advance_to(Step.COLLECT_DRONE)


func on_drone_collected() -> void:
    if current_step == Step.COLLECT_DRONE:
        advance_to(Step.REACH_LAUNCH_AREA)


func get_launch_position() -> Vector3:
    return residence.to_global(LAUNCH_OFFSET)


func has_reached_launch_area() -> bool:
    var offset := player.global_position - get_launch_position()
    return (
        Vector2(offset.x, offset.z).length() <= LAUNCH_RADIUS
        and absf(offset.y) <= 2.0
    )


func is_preparing_operation() -> bool:
    return current_step < Step.NAVIGATE


func on_inventory_opened() -> void:
    if current_step == Step.OPEN_INVENTORY:
        advance_to(Step.SELECT_DRONE)


func on_drone_selected() -> void:
    if (
        current_step == Step.OPEN_INVENTORY
        or current_step == Step.SELECT_DRONE
    ):
        if inventory.inventory_open:
            advance_to(Step.CLOSE_INVENTORY)
        else:
            advance_to(Step.DEPLOY_DRONE)


func on_drone_deployed() -> void:
    if current_step == Step.DEPLOY_DRONE:
        advance_to(Step.CONTROL_DRONE)


func on_drone_controlled() -> void:
    if current_step == Step.CONTROL_DRONE:
        advance_to(Step.NAVIGATE if optional_guidance_enabled else Step.ARM_MOTORS)


func is_flight_step() -> bool:
    return (
        (
            current_step >= Step.ARM_MOTORS
            and current_step <= Step.EXIT_DRONE
        )
        or current_step == Step.CHECK_CAPTURE
        or current_step == Step.CLOSE_CAPTURE_TERMINAL
        or (
            current_step >= Step.RECOVERY_ARM_MOTORS
            and current_step <= Step.RECOVERY_EXIT_DRONE
        )
    )


func on_navigation_instruction_finished() -> void:
    pass


func is_reconnaissance_step() -> bool:
    return (
        current_step >= Step.NAVIGATE
        and current_step <= Step.START_MONITORING
    )


func is_overnight_step() -> bool:
    return (
        current_step >= Step.EXIT_DRONE
        and current_step <= Step.CLOSE_CAPTURE_TERMINAL
    )


func is_recovery_step() -> bool:
    return (
        current_step >= Step.RECOVERY_ARM_MOTORS
        and current_step <= Step.RECOVERY_COLLECT_DRONE
    )


func is_drone_near_launch_area() -> bool:
    var offset: Vector3 = (
        drone.global_position - get_launch_position()
    )

    return Vector2(offset.x, offset.z).length() <= RECOVERY_RADIUS


func is_delivery_step() -> bool:
    return (
        current_step >= Step.RETURN_TO_COMPUTER
        and current_step <= Step.CHECK_BANK
    )


func is_application_open(title: String) -> bool:
    return (
        desktop.desktop_open
        and desktop.application_window.visible
        and desktop.application_title.text == title
    )


func get_instruction() -> Dictionary:
    match current_step:
        Step.ACCESS_COMPUTER:
            if radio_intro_pending:
                return {
                    "title": "Ouça o rádio da sua residência.",
                    "description": "Acompanhe as notícias ou desligue o rádio com E."
                }

            return {
                "title": "Acesse o computador da sua residência.",
                "description": "Aproxime-se do computador e pressione E."
            }

        Step.CHECK_MESSAGES:
            return {
                "title": "Verifique suas mensagens.",
                "description": "Clique no ícone de mensagens na barra superior."
            }

        Step.REVIEW_CONTRACT:
            if offer_visible:
                return {
                    "title": "Aceite seu primeiro contrato.",
                    "description": "Clique em Aceitar para iniciar sua primeira missão."
                }

            if messages_opened:
                return {
                    "title": "Analise a proposta de trabalho.",
                    "description": "Aceite o contrato para iniciar sua primeira missão."
                }

            return {
                "title": "Consulte suas propostas.",
                "description": "Abra Mensagens para acessar o contrato."
            }

        Step.EXIT_COMPUTER:
            return {
                "title": "Saia do computador.",
                "description": "Clique no botão destacado no canto superior direito."
            }

        Step.COLLECT_DRONE:
            return {
                "title": "Recolha seu drone.",
                "description": "Aproxime-se do equipamento e pressione E."
            }

        Step.REACH_LAUNCH_AREA:
            return {
                "title": "Vá até a lateral da sua residência.",
                "description": "Siga o marcador no minimapa."
            }

        Step.OPEN_INVENTORY:
            return {
                "title": "Abra seu inventário.",
                "description": "Pressione TAB para acessar seus equipamentos."
            }

        Step.SELECT_DRONE:
            return {
                "title": "Selecione o drone.",
                "description": "Clique no drone ou pressione 1."
            }

        Step.CLOSE_INVENTORY:
            return {
                "title": "Feche o inventário.",
                "description": "Pressione TAB ou ESC para continuar."
            }

        Step.DEPLOY_DRONE:
            return {
                "title": "Posicione o drone.",
                "description": "Olhe para uma superfície plana e pressione E."
            }

        Step.CONTROL_DRONE:
            return {
                "title": "Assuma o controle do drone.",
                "description": "Pressione V para controlar o drone. Pressione V novamente para sair."
            }

        Step.ARM_MOTORS:
            return {
                "title": "Arme os motores.",
                "description": "Pressione F para preparar o drone."
            }

        Step.TAKEOFF:
            return {
                "title": "Decole.",
                "description": "Mantenha Espaço pressionado para subir."
            }

        Step.MOVE_DRONE:
            return {
                "title": "Movimente o drone.",
                "description": "Utilize W, A, S e D para se deslocar."
            }

        Step.ROTATE_DRONE:
            return {
                "title": "Controle a direção.",
                "description": "Utilize Q e E para girar o drone."
            }

        Step.CONTROL_ALTITUDE:
            return {
                "title": "Controle a altitude.",
                "description": "Espaço para subir e Shift para descer."
            }

        Step.SWITCH_CAMERA:
            return {
                "title": "Alterne a câmera do drone.",
                "description": "Pressione C para mudar a perspectiva."
            }

        Step.SURVEILLANCE_AWARENESS:
            return {
                "title": "Evite as câmeras de segurança.",
                "description": "Ganhe altitude e observe as câmeras indicadas no minimapa."
            }

        Step.DETECTION_CONSEQUENCES:
            return {
                "title": "Suas ações têm consequências.",
                "description": "Se uma câmera piscar em vermelho no minimapa, você foi detectado. Sua missão poderá mudar."
            }

        Step.NAVIGATE:
            return {
                "title": "Conduza o drone até o edifício.",
                "description": "O destino da operação foi marcado no minimapa."
            }

        Step.POSITION_ABOVE_ROOF:
            return {
                "title": "Posicione o drone.",
                "description": "Sobrevoe uma área livre do telhado."
            }

        Step.LAND_ON_ROOF:
            return {
                "title": "Realize o pouso.",
                "description": "Mantenha Shift pressionado para descer."
            }

        Step.DISARM_MOTORS:
            return {
                "title": "Desarme os motores.",
                "description": "Após pousar, pressione F."
            }

        Step.SCAN_NETWORKS:
            return {
                "title": "Escaneie as redes.",
                "description": "Pressione H para localizar as redes."
            }

        Step.OPEN_TERMINAL:
            return {
                "title": "Acesse o terminal remoto.",
                "description": "Pressione J para abrir o terminal."
            }

        Step.LAUNCH_PROGRAM:
            return {
                "title": "Execute o JohnHacked.",
                "description": "Execute o programa e leia a documentação."
            }

        Step.START_MONITORING:
            return {
                "title": "Inicie o monitoramento.",
                "description": "Selecione CORP-NET-01 e inicie a operação."
            }

        Step.EXIT_DRONE:
            return {
                "title": "Deixe o drone monitorando.",
                "description": "Feche o terminal com J e pressione V para retornar ao personagem."
            }

        Step.SLEEP_AT_HOME:
            return {
                "title": "Descanse até a próxima noite.",
                "description": "Vá até sua cama e pressione E para dormir."
            }

        Step.RETURN_TO_LAUNCH_AREA:
            return {
                "title": "Retorne à área de lançamento.",
                "description": "Vá até a lateral da sua residência."
            }

        Step.RECONNECT_DRONE:
            return {
                "title": "Reconecte-se ao drone.",
                "description": "Pressione V para assumir o controle."
            }

        Step.CHECK_CAPTURE:
            return get_capture_instruction()

        Step.CLOSE_CAPTURE_TERMINAL:
            return {
                "title": "Credencial capturada com sucesso.",
                "description": "Confira o arquivo e pressione J novamente para fechar o terminal."
            }

        Step.RECOVERY_ARM_MOTORS:
            return {
                "title": "Arme os motores novamente.",
                "description": "Pressione F para preparar o drone."
            }

        Step.RECOVERY_TAKEOFF:
            return {
                "title": "Decole do telhado.",
                "description": "Mantenha Espaço pressionado para subir."
            }

        Step.RECOVERY_NAVIGATE:
            return {
                "title": "Retorne à sua residência.",
                "description": "Siga o marcador até a área de lançamento."
            }

        Step.RECOVERY_LAND:
            return {
                "title": "Pouse próximo à sua residência.",
                "description": "Mantenha Shift pressionado para descer."
            }

        Step.RECOVERY_DISARM:
            return {
                "title": "Desarme os motores.",
                "description": "Pressione F após o pouso."
            }

        Step.RECOVERY_EXIT_DRONE:
            return {
                "title": "Retorne ao personagem.",
                "description": "Pressione V para sair do drone e retornar ao personagem."
            }

        Step.RECOVERY_COLLECT_DRONE:
            return {
                "title": "Recolha seu equipamento.",
                "description": "Olhe para o drone e pressione E."
            }

        Step.RETURN_TO_COMPUTER:
            return {
                "title": "Retorne ao computador.",
                "description": "Entre em casa e pressione E junto ao computador."
            }

        Step.OPEN_DEVICES:
            return {
                "title": "Abra o aplicativo Dispositivos.",
                "description": "Acesse o menu de aplicativos do computador."
            }

        Step.CONNECT_DRONE:
            return {
                "title": "Conecte seu drone.",
                "description": "Selecione ESP32 - Drone e conecte-o via USB."
            }

        Step.TRANSFER_CAPTURE:
            return {
                "title": "Transfira o arquivo capturado.",
                "description": "Utilize a opção de transferência do drone."
            }

        Step.OPEN_CONTRACTS:
            return {
                "title": "Abra o aplicativo Contratos.",
                "description": "Localize o contrato Acesso silencioso."
            }

        Step.SUBMIT_CONTRACT:
            return {
                "title": "Entregue o resultado da operação.",
                "description": "Envie o arquivo capturado ao contratante."
            }

        Step.CHECK_PAYMENT:
            return {
                "title": "Pagamento recebido!",
                "description": "Abra Finanças e consulte sua recompensa em Bitcoin."
            }

        Step.CHECK_MARKET:
            return {
                "title": "Conheça o mercado.",
                "description": "Acesse Mercado. O valor do Bitcoin varia com o passar do tempo."
            }

        Step.OPEN_EXCHANGE:
            return {
                "title": "Acesse a corretora.",
                "description": "Selecione Corretora para converter Bitcoin em reais."
            }

        Step.CONVERT_BITCOIN:
            return {
                "title": "Realize sua primeira conversão.",
                "description": "Selecione uma parte do seu Bitcoin e confirme a conversão. Você pode guardar o restante na carteira."
            }

        Step.CHECK_BANK:
            return {
                "title": "Consulte sua conta bancária.",
                "description": "Acesse Banco para verificar seu saldo em reais."
            }

    return {}


@onready var player: Node3D = $"../Player"
@onready var residence: Node3D = $"../PlayerResidence"
@onready var inventory = $"../PlayerInventory"
@onready var controls = $"../ControlManager"
@onready var desktop = $"../ComputerDesktop"
@onready var drone = $"../Drone"


@onready var camera_manager = $"../CameraManager"
@onready var sleep_service = $"../SleepService"

var monitoring_night: int = 0
var recovery_capture_phase: int = -1

enum CaptureInstruction { OPEN_TERMINAL, EXECUTE_PROGRAM, READ_DOCUMENTATION, VERIFY_CAPTURE }


func get_capture_instruction_phase() -> int:
    if not terminal_hud.terminal_open:
        return CaptureInstruction.OPEN_TERMINAL
    match terminal_hud.header.text:
        "JOHNHACKED":
            return CaptureInstruction.VERIFY_CAPTURE
        "JOHNHACKED / DOCUMENTAÇÃO":
            return CaptureInstruction.READ_DOCUMENTATION
    return CaptureInstruction.EXECUTE_PROGRAM


func get_capture_instruction() -> Dictionary:
    match get_capture_instruction_phase():
        CaptureInstruction.OPEN_TERMINAL:
            return {
                "title": "Abra o terminal do drone.",
                "description": "Pressione J para acessar os programas."
            }
        CaptureInstruction.EXECUTE_PROGRAM:
            return {
                "title": "Execute o JohnHacked.",
                "description": "Clique em Executar programa."
            }
        CaptureInstruction.READ_DOCUMENTATION:
            return {
                "title": "Continue para o JohnHacked.",
                "description": "Leia a documentação e clique em Entendi - Continuar."
            }
        CaptureInstruction.VERIFY_CAPTURE:
            return {
                "title": "Verifique a captura da credencial.",
                "description": "Confira o estado da operação no JohnHacked."
            }
    return {}



func _ready() -> void:
    add_to_group("tutorial_service")
    _initialize_optional_guidance()
    camera_manager.camera_changed.connect(on_camera_changed)
    step_changed.connect(_sync_intro_exit_timer)
    _setup_radio_intro()
    _sync_intro_exit_timer(current_step)
    call_deferred("_setup_radio_intro")


func on_camera_changed(_fpv: bool) -> void:
    if has_flight_guidance():
        flight_guide.camera_changed()

    if current_step != Step.SWITCH_CAMERA:
        return

    if controls.current_mode != controls.ControlMode.DRONE:
        return

    advance_to(Step.SURVEILLANCE_AWARENESS)


func _process(_delta: float) -> void:
    if mission_service.has_security_incident():
        return

    if flight_guide.active and has_flight_guidance():
        flight_guide.update(drone, _delta)

    if is_completed():
        return

    # Physical flight training does not advance the mission.
    # Mission preparation can continue even if the drone was deployed in free roam.
    if optional_guidance_enabled and current_step >= Step.COLLECT_DRONE and current_step <= Step.CONTROL_DRONE:
        if not drone.is_stored() and (drone.has_launch_position or drone_used_this_session):
            if controls.current_mode == controls.ControlMode.DRONE:
                advance_to(Step.NAVIGATE)
            elif current_step < Step.CONTROL_DRONE:
                advance_to(Step.CONTROL_DRONE)

    synchronize_recovery_progress()

    if is_delivery_step():
        update_delivery_tutorial()
        return

    if desktop.desktop_open:
        return

    match current_step:
        Step.COLLECT_DRONE:
            if inventory.has_drone():
                on_drone_collected()

        Step.REACH_LAUNCH_AREA:
            if has_reached_launch_area():
                advance_to(Step.OPEN_INVENTORY)

        Step.OPEN_INVENTORY:
            if inventory.is_drone_selected():
                on_drone_selected()
            elif inventory.inventory_open:
                on_inventory_opened()

        Step.SELECT_DRONE:
            if inventory.is_drone_selected():
                on_drone_selected()

        Step.CLOSE_INVENTORY:
            if not inventory.inventory_open:
                if inventory.is_drone_selected():
                    advance_to(Step.DEPLOY_DRONE)
                else:
                    current_step = Step.OPEN_INVENTORY
                    step_changed.emit(current_step)

        Step.DEPLOY_DRONE:
            if not inventory.has_drone() and not drone.is_stored():
                on_drone_deployed()

        Step.CONTROL_DRONE:
            if controls.current_mode == controls.ControlMode.DRONE:
                on_drone_controlled()

    if is_recovery_step():
        update_recovery_tutorial()
    elif is_overnight_step():
        update_overnight_tutorial()
    elif is_reconnaissance_step():
        update_reconnaissance()
    elif is_flight_step():
        update_flight_training(_delta)


func update_flight_training(delta: float) -> void:
    if controls.current_mode != controls.ControlMode.DRONE:
        return

    if drone.is_stored() or not drone.controls_enabled:
        return

    var status: String = drone.get_aircraft_status()
    var position: Vector3 = drone.global_position

    if status == "DESTROYED" or drone.reset_requested:
        return

    if current_step in [
        Step.SURVEILLANCE_AWARENESS,
        Step.DETECTION_CONSEQUENCES
    ]:
        if not drone.is_flying():
            return

        security_instruction_elapsed += delta

        if security_instruction_elapsed >= SECURITY_INSTRUCTION_DURATION:
            if current_step == Step.SURVEILLANCE_AWARENESS:
                advance_to(Step.DETECTION_CONSEQUENCES)
            else:
                advance_to(Step.NAVIGATE)

        return

    match current_step:
        Step.ARM_MOTORS:
            if status == "ARMED" or status == "FLYING":
                reference_position = position
                advance_to(Step.TAKEOFF)

        Step.TAKEOFF:
            if (
                drone.is_flying()
                and position.y - reference_position.y >= TAKEOFF_HEIGHT
            ):
                reference_position = position
                advance_to(Step.MOVE_DRONE)

        Step.MOVE_DRONE:
            if not drone.is_flying():
                return

            var offset: Vector3 = position - reference_position
            offset.y = 0.0

            if offset.length() >= MOVEMENT_DISTANCE:
                reference_heading = drone.global_rotation.y
                advance_to(Step.ROTATE_DRONE)

        Step.ROTATE_DRONE:
            if not drone.is_flying():
                return

            var rotation_delta: float = absf(
                angle_difference(
                    reference_heading,
                    drone.global_rotation.y
                )
            )

            if rotation_delta >= deg_to_rad(ROTATION_ANGLE):
                reference_position = position
                altitude_climbed = false
                peak_altitude = position.y

                advance_to(Step.CONTROL_ALTITUDE)

        Step.CONTROL_ALTITUDE:
            if not drone.is_flying():
                return

            if not altitude_climbed:
                if position.y - reference_position.y >= ALTITUDE_DISTANCE:
                    altitude_climbed = true
                    peak_altitude = position.y
            else:
                peak_altitude = maxf(
                    peak_altitude,
                    position.y
                )

                if peak_altitude - position.y >= ALTITUDE_DISTANCE:
                    advance_to(Step.SWITCH_CAMERA)


const Building = preload(
    "res://scripts/environment/buildings/reconnaissance_building.gd"
)

const CorporateNetwork = preload(
    "res://scripts/network/corporate_network.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

const APPROACH_DISTANCE: float = 15.0

@onready var mission_service = $"../MissionService"
@onready var hacking_service = $"../HackingService"
@onready var scanner_hud = $"../NetworkScannerHUD"
@onready var terminal_hud = $"../HackingTerminalHUD"


func update_reconnaissance() -> void:
    var mission = (
        mission_service.get_manager().get_active_mission()
    )

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    if controls.current_mode != controls.ControlMode.DRONE:
        return

    if drone.is_stored():
        return

    var status: String = drone.get_aircraft_status()

    if status == "DESTROYED" or drone.reset_requested:
        return

    var building: Node3D = hacking_service.building

    var local_position: Vector3 = building.to_local(
        drone.global_position
    )

    var horizontal_distance: float = Vector2(
        local_position.x,
        local_position.z
    ).length()

    var above_roof: bool = (
        absf(local_position.x) <= Building.WIDTH / 2.0 - 1.0
        and absf(local_position.z) <= Building.DEPTH / 2.0 - 1.0
        and local_position.y >= Building.HEIGHT
    )

    var monitoring = mission.get_objective(
        NightReconnaissance.START_MONITORING
    )

    if (
        monitoring != null
        and monitoring.is_completed()
        and hacking_service.operation.is_monitoring()
    ):
        monitoring_night = sleep_service.get_current_night()
        advance_to(Step.EXIT_DRONE)
        return

    match current_step:
        Step.NAVIGATE:
            if horizontal_distance <= APPROACH_DISTANCE:
                advance_to(Step.POSITION_ABOVE_ROOF)

        Step.POSITION_ABOVE_ROOF:
            if above_roof:
                advance_to(Step.LAND_ON_ROOF)

        Step.LAND_ON_ROOF:
            if hacking_service.is_on_rooftop() and drone.grounded:
                advance_to(Step.DISARM_MOTORS)

        Step.DISARM_MOTORS:
            if (
                hacking_service.is_on_rooftop()
                and drone.can_be_collected()
            ):
                advance_to(Step.SCAN_NETWORKS)

        Step.SCAN_NETWORKS:
            if terminal_hud.terminal_open:
                advance_to(Step.LAUNCH_PROGRAM)
                return

            if scanner_hud.scanner.active:
                for network in scanner_hud.scanner.get_results():
                    if network["id"] == CorporateNetwork.ROUTER_ID:
                        advance_to(Step.OPEN_TERMINAL)
                        break

        Step.OPEN_TERMINAL:
            if terminal_hud.terminal_open:
                advance_to(Step.LAUNCH_PROGRAM)

        Step.LAUNCH_PROGRAM:
            if (
                terminal_hud.terminal_open
                and terminal_hud.introduction_read
                and terminal_hud.header.text == "JOHNHACKED"
            ):
                advance_to(Step.START_MONITORING)


func update_overnight_tutorial() -> void:
    var drone_mode: bool = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    match current_step:
        Step.EXIT_DRONE:
            if not drone_mode and not terminal_hud.terminal_open:
                advance_to(Step.SLEEP_AT_HOME)

        Step.SLEEP_AT_HOME:
            if (
                not sleep_service.sleeping
                and sleep_service.get_current_night() > monitoring_night
            ):
                advance_to(Step.RETURN_TO_LAUNCH_AREA)

        Step.RETURN_TO_LAUNCH_AREA:
            # V may be pressed before reaching the exact launch marker.
            if drone_mode:
                advance_to(Step.CHECK_CAPTURE)
            elif has_reached_launch_area():
                advance_to(Step.RECONNECT_DRONE)

        Step.RECONNECT_DRONE:
            if drone_mode:
                advance_to(Step.CHECK_CAPTURE)

        Step.CHECK_CAPTURE:
            if not drone_mode:
                return
            var phase := get_capture_instruction_phase()
            if (
                phase == CaptureInstruction.VERIFY_CAPTURE
                and hacking_service.operation.has_capture()
            ):
                advance_to(Step.CLOSE_CAPTURE_TERMINAL)
            elif phase != recovery_capture_phase:
                recovery_capture_phase = phase
                # Reuse the existing HUD event, only when the screen changes.
                step_changed.emit(current_step)

        Step.CLOSE_CAPTURE_TERMINAL:
            if not terminal_hud.terminal_open:
                advance_to(Step.RECOVERY_ARM_MOTORS)


func update_recovery_tutorial() -> void:
    var drone_mode: bool = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    var status: String = str(drone.get_aircraft_status())

    match current_step:
        Step.RECOVERY_ARM_MOTORS:
            if drone_mode and status in ["ARMED", "FLYING"]:
                reference_position = drone.global_position
                advance_to(Step.RECOVERY_TAKEOFF)

        Step.RECOVERY_TAKEOFF:
            if (
                drone_mode
                and status == "FLYING"
                and drone.global_position.y
                    >= reference_position.y + TAKEOFF_HEIGHT
            ):
                advance_to(Step.RECOVERY_NAVIGATE)

        Step.RECOVERY_NAVIGATE:
            if drone_mode and is_drone_near_launch_area():
                advance_to(Step.RECOVERY_LAND)

        Step.RECOVERY_LAND:
            if (
                drone_mode
                and is_drone_near_launch_area()
                and drone.grounded
                and absf(
                    drone.global_position.y
                    - get_launch_position().y
                ) <= 2.0
            ):
                advance_to(Step.RECOVERY_DISARM)

        Step.RECOVERY_DISARM:
            if (
                drone_mode
                and is_drone_near_launch_area()
                and drone.can_be_collected()
            ):
                advance_to(Step.RECOVERY_EXIT_DRONE)

        Step.RECOVERY_EXIT_DRONE:
            if not drone_mode:
                advance_to(Step.RECOVERY_COLLECT_DRONE)

        Step.RECOVERY_COLLECT_DRONE:
            if (
                inventory.has_drone()
                and inventory.stored_drone == drone
                and drone.is_stored()
            ):
                advance_to(Step.RETURN_TO_COMPUTER)


@onready var finance_service = $"../FinanceService"


func update_delivery_tutorial() -> void:
    var manager = mission_service.get_manager()
    var mission = manager.get_mission(
        NightReconnaissance.MISSION_ID
    )

    if mission == null:
        return

    var transfer = mission.get_objective(
        NightReconnaissance.TRANSFER_FILE
    )

    var paid: bool = finance_service.has_received_reward(
        NightReconnaissance.MISSION_ID
    )

    if paid and is_mission_guidance_hidden():
        _finish_skipped_mission_if_paid()
        return

    if paid and current_step < Step.CHECK_PAYMENT:
        advance_to(Step.CHECK_PAYMENT)
        return

    if (
        current_step < Step.OPEN_CONTRACTS
        and transfer != null
        and transfer.is_completed()
    ):
        advance_to(Step.OPEN_CONTRACTS)
        return

    match current_step:
        Step.RETURN_TO_COMPUTER:
            if desktop.desktop_open:
                advance_to(Step.OPEN_DEVICES)

        Step.OPEN_DEVICES:
            if is_application_open("Dispositivos"):
                advance_to(Step.CONNECT_DRONE)

        Step.CONNECT_DRONE:
            var device = desktop.device_manager.get_device("drone-001")

            if device != null and device.connected:
                advance_to(Step.TRANSFER_CAPTURE)

        Step.TRANSFER_CAPTURE:
            if transfer != null and transfer.is_completed():
                advance_to(Step.OPEN_CONTRACTS)

        Step.OPEN_CONTRACTS:
            if is_application_open("Contratos"):
                advance_to(Step.SUBMIT_CONTRACT)

        Step.SUBMIT_CONTRACT:
            if paid:
                advance_to(Step.CHECK_PAYMENT)

        Step.CHECK_PAYMENT:
            if paid and is_finance_section_open("wallet"):
                advance_to(Step.CHECK_MARKET)

        Step.CHECK_MARKET:
            if is_finance_section_open("market"):
                advance_to(Step.OPEN_EXCHANGE)

        Step.OPEN_EXCHANGE:
            if is_finance_section_open("exchange"):
                advance_to(Step.CONVERT_BITCOIN)

        Step.CONVERT_BITCOIN:
            if not finance_service.get_conversion_history().is_empty():
                advance_to(Step.CHECK_BANK)

        Step.CHECK_BANK:
            if is_finance_section_open("bank"):
                if advance_to(Step.COMPLETED):
                    if preferences.mission != "skipped":
                        preferences.set_choice("mission", "completed")
                    print("[Tutorial] Financial tutorial completed.")
                    print("[Tutorial] First mission tutorial completed.")

                    mission_service.receive_second_offer()


func synchronize_recovery_progress() -> void:
    if current_step >= Step.RETURN_TO_COMPUTER:
        return

    var mission = (
        mission_service.get_manager().get_active_mission()
    )

    if mission == null:
        return

    if mission.mission_id != NightReconnaissance.MISSION_ID:
        return

    var capture = mission.get_objective(
        NightReconnaissance.CAPTURE_CREDENTIAL
    )

    var recovery = mission.get_objective(
        NightReconnaissance.RECOVER_DRONE
    )

    if capture == null or recovery == null:
        return

    if not capture.is_completed():
        return

    # A real capture can finish while the tutorial still shows an earlier
    # instruction (e.g. free-roam flight or an interrupted operation).
    if current_step < Step.RETURN_TO_LAUNCH_AREA:
        if hacking_service.operation.has_capture():
            advance_to(Step.RETURN_TO_LAUNCH_AREA)

    if not recovery.is_completed():
        return

    if not hacking_service.operation.has_capture():
        return

    if not inventory.has_drone():
        return

    if inventory.stored_drone != drone:
        return

    if not drone.is_stored():
        return

    advance_to(Step.RETURN_TO_COMPUTER)

    print("[Tutorial] Recovery progress synchronized.")


func is_finance_section_open(section: String) -> bool:
    if not is_application_open("Finanças"):
        return false

    var application = desktop.active_application

    if not is_instance_valid(application):
        return false

    if not application.has_method("get_current_section"):
        return false

    return application.get_current_section() == section


func is_financial_step() -> bool:
    return (
        current_step >= Step.CHECK_PAYMENT
        and current_step <= Step.CHECK_BANK
    )


func get_mission_02_step() -> int:
    var steps = Mission02Tutorial.Step

    if preferences.mission == "skipped":
        return steps.INACTIVE

    if not is_completed():
        return steps.INACTIVE

    if mission_service.has_security_incident():
        return steps.INACTIVE

    if not desktop.desktop_open:
        return steps.INACTIVE

    var mission = (
        mission_service.get_manager().get_active_mission()
    )

    if mission == null:
        return steps.INACTIVE

    if mission.mission_id != Mission02Contract.MISSION_ID:
        return steps.INACTIVE

    var recovery = mission.get_objective(
        Mission02Contract.RECOVER_USB
    )

    if recovery == null or not recovery.is_completed():
        return steps.INACTIVE

    var transfer = mission.get_objective(
        Mission02Contract.TRANSFER_FILE
    )

    if transfer == null:
        return steps.INACTIVE

    if transfer.is_completed():
        if not is_application_open("Contratos"):
            return steps.OPEN_CONTRACTS

        if not is_instance_valid(desktop.active_application):
            return steps.OPEN_CONTRACTS

        if desktop.active_application.selected_id != mission.mission_id:
            return steps.SELECT_CONTRACT

        return steps.SUBMIT_CONTRACT

    if not inventory.has_mission_item(MissionUSBData.ITEM_ID):
        return steps.INACTIVE

    if not is_application_open("Dispositivos"):
        return steps.OPEN_DEVICES

    if not is_instance_valid(desktop.active_application):
        return steps.OPEN_DEVICES

    if desktop.active_application.selected_id != MissionUSBData.DEVICE_ID:
        return steps.SELECT_USB

    var device = desktop.device_manager.get_device(
        MissionUSBData.DEVICE_ID
    )

    if device == null or not device.connected:
        return steps.CONNECT_USB

    return steps.TRANSFER_FILE


func get_mission_02_instruction() -> Dictionary:
    return Mission02Tutorial.get_instruction(
        get_mission_02_step()
    )
