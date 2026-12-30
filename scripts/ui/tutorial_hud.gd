extends CanvasLayer

const ACCENT := Color("#7fffd0")
const MUTED := Color("#94a3b8")
const DISPLAY_DURATION: float = 8.0
const FADE_DURATION: float = 0.5

const POSTPONE_DURATION: float = 5.0

const Mission03 = preload(
    "res://scripts/missions/contracts/mission_03.gd"
)


var contract_postponed: bool = false
var postpone_remaining: float = 0.0

var remaining_time: float = DISPLAY_DURATION
var incident_tutorial_visible: bool = false
var guidance_kind := ""
var flight_display_step := -1

@onready var tutorial = $"../TutorialService"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"
@onready var controls = $"../ControlManager"
@onready var terminal_hud = $"../HackingTerminalHUD"
@onready var mission_hud = $"../MissionHUD"

var root: Control
var panel: PanelContainer
var heading_label: Label
var title_label: Label
var description_label: Label


func _ready() -> void:
    layer = 9

    create_interface()

    tutorial.step_changed.connect(on_step_changed)

    desktop.offer_popup.offer_postponed.connect(
        on_offer_postponed
    )

    refresh()

    print("[Tutorial] Interface initialized.")


func create_interface() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel = PanelContainer.new()
    root.add_child(panel)

    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER_TOP
    )

    panel.offset_left = -230
    panel.offset_right = 230
    panel.offset_top = 24
    panel.offset_bottom = 110

    var style := StyleBoxFlat.new()

    style.bg_color = Color(0.06, 0.09, 0.13, 0.94)
    style.border_color = Color("#344c4b")

    style.set_border_width_all(1)
    style.set_corner_radius_all(8)

    style.content_margin_left = 16
    style.content_margin_right = 16
    style.content_margin_top = 12
    style.content_margin_bottom = 12

    panel.add_theme_stylebox_override("panel", style)

    var layout := VBoxContainer.new()
    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE

    layout.add_theme_constant_override("separation", 5)

    panel.add_child(layout)

    heading_label = make_label(
        "PRIMEIROS PASSOS", 12, ACCENT
    )

    layout.add_child(heading_label)

    title_label = make_label("", 17, Color.WHITE)
    layout.add_child(title_label)

    description_label = make_label("", 13, MUTED)
    layout.add_child(description_label)


func make_label(
    text: String,
    font_size: int,
    color: Color
) -> Label:
    var label := Label.new()

    label.text = text

    label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )
    label.modulate = color

    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    label.add_theme_font_size_override(
        "font_size",
        font_size
    )

    return label


func on_step_changed(_step: int) -> void:
    contract_postponed = false
    postpone_remaining = 0.0

    remaining_time = DISPLAY_DURATION
    panel.modulate.a = 1.0
    refresh()


func refresh() -> void:
    guidance_kind = ""
    if tutorial.has_flight_guidance() and not terminal_hud.terminal_open and not tutorial.mission_service.has_security_incident():
        show_independent_flight()
        return
    if tutorial.is_mission_guidance_hidden():
        panel.hide()
        return
    if tutorial.is_exploration_intro_hidden() or tutorial.is_completed():
        panel.hide()
        return

    var instruction: Dictionary = (
        tutorial.get_instruction()
    )

    if tutorial.is_financial_step():
        heading_label.text = "EDUCAÇÃO FINANCEIRA"
    elif tutorial.is_delivery_step():
        heading_label.text = "ENTREGA DA OPERAÇÃO"
    elif tutorial.is_recovery_step():
        heading_label.text = "RECUPERAÇÃO"
    elif tutorial.is_overnight_step():
        heading_label.text = "MONITORAMENTO"
    elif tutorial.is_reconnaissance_step():
        heading_label.text = "RECONHECIMENTO"
    elif tutorial.get_current_step() == tutorial.Step.DETECTION_CONSEQUENCES:
        heading_label.text = "SEGURANÇA OPERACIONAL"
    elif tutorial.is_flight_step():
        heading_label.text = "TREINAMENTO DE VOO"
    else:
        heading_label.text = "PRIMEIROS PASSOS"

    title_label.text = instruction.get("title", "")
    description_label.text = instruction.get(
        "description", ""
    )
    if tutorial.get_current_step() != tutorial.Step.ACCESS_COMPUTER:
        guidance_kind = "mission"
        description_label.text += "  •  F2: Pular tutorial"


func show_independent_flight() -> void:
    if guidance_kind != "flight" or flight_display_step != int(tutorial.flight_guide.step):
        flight_display_step = int(tutorial.flight_guide.step)
        var instruction: Dictionary = tutorial.get_flight_instruction()
        heading_label.text = "TREINAMENTO DE VOO"
        title_label.text = instruction.get("title", "")
        description_label.text = str(instruction.get("description", "")) + "  •  F2: Pular tutorial"
    guidance_kind = "flight"
    var width := minf(460.0, get_viewport().get_visible_rect().size.x - 48.0)
    panel.offset_left = -width * 0.5
    panel.offset_right = width * 0.5
    panel.offset_top = 136.0
    panel.offset_bottom = 222.0
    panel.modulate.a = 1.0
    panel.show()


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if event.physical_keycode != KEY_F2 or not panel.is_visible_in_tree():
        return
    if guidance_kind == "flight" and tutorial.has_flight_guidance():
        tutorial.skip_flight_guidance()
    elif guidance_kind == "mission" and not tutorial.is_mission_guidance_hidden():
        tutorial.skip_mission_guidance()
    else:
        return
    guidance_kind = ""
    refresh()
    get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
    var mission_service = get_node_or_null("../MissionService")

    if is_instance_valid(mission_service):
        if mission_service.has_security_incident():
            guidance_kind = ""
            update_incident_tutorial()
            return

    if incident_tutorial_visible:
        incident_tutorial_visible = false
        refresh()

    if is_instance_valid(mission_service):
        if update_mission_03_tutorial(mission_service):
            guidance_kind = ""
            return


    if tutorial.has_flight_guidance() and not terminal_hud.terminal_open:
        show_independent_flight()
        return
    if guidance_kind == "flight":
        refresh()
    if tutorial.is_mission_guidance_hidden():
        guidance_kind = ""
        panel.hide()
        return

    if tutorial.is_completed():
        update_mission_02_tutorial()
        return

    if tutorial.is_exploration_intro_hidden():
        panel.hide()
        return

    # Finance renders its own in-flow guidance, preserving tabs and actions.
    if tutorial.is_financial_step() and tutorial.is_application_open("Finanças"):
        panel.hide()
        return

    var step: int = tutorial.get_current_step()

    if contract_postponed and step in [
        tutorial.Step.CHECK_MESSAGES,
        tutorial.Step.REVIEW_CONTRACT
    ]:
        postpone_remaining = maxf(
            0.0,
            postpone_remaining - _delta
        )

        if postpone_remaining <= 0.0:
            panel.hide()
            return


    var desktop_step: bool = (
        step == tutorial.Step.CHECK_MESSAGES
        or step == tutorial.Step.REVIEW_CONTRACT
        or step == tutorial.Step.EXIT_COMPUTER
    )

    var inventory_step: bool = (
        step == tutorial.Step.SELECT_DRONE
        or step == tutorial.Step.CLOSE_INVENTORY
    )

    var drone_mode: bool = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    var flight_step: bool = tutorial.is_flight_step()

    var correct_mode: bool = (
        drone_mode if flight_step else not drone_mode
    )

    var can_display: bool = (
        not tutorial.is_completed()
        and correct_mode
        and (not desktop.desktop_open or desktop_step)
        and (not inventory.inventory_open or inventory_step)
    )

    if tutorial.is_delivery_step():
        can_display = (
            not drone_mode
            and not inventory.inventory_open
        )

    if drone_mode and tutorial.drone.is_tipped_over():
        panel.hide()
        return

    if not can_display:
        panel.hide()
        return

    var top_offset: float = 24.0

    if terminal_hud.terminal_open:
        top_offset = 12.0
    elif drone_mode:
        top_offset = 136.0
    elif desktop.desktop_open:
        top_offset = 48.0

    var viewport_width: float = (
        get_viewport().get_visible_rect().size.x
    )

    var tutorial_width: float = minf(
        460.0,
        viewport_width - 48.0
    )

    panel.offset_left = -tutorial_width / 2.0
    panel.offset_right = tutorial_width / 2.0

    if (
        not drone_mode
        and not desktop.desktop_open
        and not inventory.inventory_open
    ):
        var mission_panel: Control = (
            mission_hud.mission_progress_panel
        )

        if (
            is_instance_valid(mission_panel)
            and mission_panel.is_visible_in_tree()
        ):
            var mission_rect := mission_panel.get_global_rect()

            var tutorial_left: float = (
                viewport_width / 2.0
                - tutorial_width / 2.0
            )

            if mission_rect.end.x + 16.0 > tutorial_left:
                top_offset = maxf(
                    top_offset,
                    mission_rect.end.y + 16.0
                )

    panel.offset_top = top_offset
    panel.offset_bottom = top_offset + 86.0

    panel.show()

    panel.modulate.a = 1.0


func update_incident_tutorial() -> void:
    var instruction: Dictionary = (
        desktop.get_incident_tutorial_instruction()
    )

    if instruction.is_empty():
        panel.hide()
        return

    incident_tutorial_visible = true

    heading_label.text = "APAGANDO RASTROS"

    title_label.text = str(
        instruction.get("title", "")
    )

    description_label.text = str(
        instruction.get("description", "")
    )

    var viewport_width: float = (
        get_viewport().get_visible_rect().size.x
    )

    var tutorial_width: float = minf(
        460.0,
        viewport_width - 48.0
    )

    panel.offset_left = -tutorial_width / 2.0
    panel.offset_right = tutorial_width / 2.0

    panel.offset_top = 48.0
    panel.offset_bottom = 134.0

    panel.modulate.a = 1.0
    panel.show()


func on_offer_postponed() -> void:
    contract_postponed = true
    postpone_remaining = POSTPONE_DURATION


func update_mission_02_tutorial() -> void:
    var instruction: Dictionary = (
        tutorial.get_mission_02_instruction()
    )

    if instruction.is_empty():
        panel.hide()
        return

    heading_label.text = "ENTREGA DA OPERAÇÃO"
    guidance_kind = "mission"

    title_label.text = instruction.get("title", "")
    description_label.text = str(instruction.get("description", "")) + "  •  F2: Pular tutorial"

    var viewport_width: float = (
        get_viewport().get_visible_rect().size.x
    )

    var tutorial_width: float = minf(
        460.0,
        viewport_width - 48.0
    )

    panel.offset_left = -tutorial_width / 2.0
    panel.offset_right = tutorial_width / 2.0

    panel.offset_top = 48.0
    panel.offset_bottom = 134.0

    panel.modulate.a = 1.0
    panel.show()


func update_mission_03_tutorial(mission_service) -> bool:
    var manager = mission_service.get_manager()

    var mission = manager.get_mission(
        Mission03.MISSION_ID
    )

    var debug_mode: bool = (
        OS.is_debug_build()
        and "--test-security-alert" in OS.get_cmdline_user_args()
    )

    var active: bool = (
        mission != null
        and mission == manager.get_active_mission()
    )

    if not active:
        if not debug_mode:
            return false

        if (
            mission != null
            and mission.state == mission.State.COMPLETED
        ):
            panel.hide()
            return true

        if desktop.desktop_open:
            show_mission_03_instruction(
                "Verifique a segurança do sistema.",
                "Aguarde a notificação de ameaça detectada."
            )
        else:
            show_mission_03_instruction(
                "Acesse o computador.",
                "Abra o computador para investigar a ameaça."
            )

        return true

    if not desktop.desktop_open:
        show_mission_03_instruction(
            "Retorne ao computador.",
            "Continue a investigação no aplicativo Segurança."
        )

        return true

    var event: Dictionary = (
        mission_service.computer_security.get_event(
            mission_service.mission_03_event_id
        )
    )

    if event.is_empty():
        panel.hide()
        return true

    if event.get("quarantined", false):
        if mission_service.mission_03_message_sent:
            show_mission_03_instruction(
                "Leia a mensagem do comprador.",
                "Abra o aplicativo Mensagens e consulte "
                + "a mensagem de Anônimo."
            )
        else:
            show_mission_03_instruction(
                "Aguarde.",
                "A ameaça foi neutralizada."
            )

    elif event.get("origin", "unknown") == "usb":
        show_mission_03_instruction(
            "Coloque o arquivo em quarentena.",
            "Isole o arquivo malicioso para proteger "
            + "seu computador."
        )

    elif event.get("report_reviewed", false):
        show_mission_03_instruction(
            "Rastreie a origem da ameaça.",
            "Identifique o arquivo responsável "
            + "pela atividade maliciosa."
        )

    elif event.get("analysis", "") == "completed":
        show_mission_03_instruction(
            "Consulte o relatório de segurança.",
            "Verifique as informações identificadas "
            + "durante a análise."
        )

    elif event.get("analysis", "") == "running":
        show_mission_03_instruction(
            "Aguarde a análise profunda.",
            "O sistema está investigando a ameaça."
        )

    else:
        show_mission_03_instruction(
            "Inicie a análise profunda.",
            "Utilize o aplicativo Segurança."
        )

    return true


func show_mission_03_instruction(
    title: String,
    description: String
) -> void:
    if inventory.inventory_open:
        panel.hide()
        return

    if controls.current_mode == controls.ControlMode.DRONE:
        panel.hide()
        return

    heading_label.text = "INVESTIGAÇÃO DIGITAL"

    title_label.text = title
    description_label.text = description

    var viewport_width: float = (
        get_viewport().get_visible_rect().size.x
    )

    var tutorial_width: float = minf(
        460.0,
        viewport_width - 48.0
    )

    var top_offset: float = (
        48.0 if desktop.desktop_open else 24.0
    )

    panel.offset_left = -tutorial_width / 2.0
    panel.offset_right = tutorial_width / 2.0

    panel.offset_top = top_offset
    panel.offset_bottom = top_offset + 86.0

    panel.modulate.a = 1.0
    panel.show()
