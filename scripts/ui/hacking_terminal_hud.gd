extends CanvasLayer

const ProgramRegistry = preload(
    "res://scripts/hacking/program_registry.gd"
)

const JohnHacked = preload(
    "res://scripts/hacking/john_hacked.gd"
)

const ACCENT := Color("#7fffd0")
const MUTED := Color("#94a3b8")
const WARNING := Color("#ffb347")
const BACKGROUND := Color("#0c151b")

@onready var player = $"../Player"
@onready var drone = $"../Drone"
@onready var controls = $"../ControlManager"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"
@onready var scanner_hud = $"../NetworkScannerHUD"
@onready var sleep_service = $"../SleepService"

@onready var hacking_service = $"../HackingService"

var selected_network_id: String = ""
var registry := ProgramRegistry.new()

var terminal_open: bool = false
var introduction_read: bool = false

var previous_mouse_mode: Input.MouseMode
var previous_control_input: bool
var previous_drone_input: bool
var previous_player_controls: bool
var terminal_source := ""

var root: Control
var content: VBoxContainer
var header: Label
var hint: Label
const InvestigationCaseHUD = preload("res://scripts/ui/investigation_case_hud.gd")
var case_hud: InvestigationCaseHUD


func _ready() -> void:
    layer = 8

    registry.register_program(
        JohnHacked.PROGRAM_ID,
        JohnHacked.DISPLAY_NAME,
        JohnHacked.DESCRIPTION,
        JohnHacked.VERSION
    )

    registry.register_program(
        "residence_trace",
        "Rastro",
        "Investigação de redes residenciais virtuais.",
        "0.1.0"
    )

    create_interface()
    case_hud = InvestigationCaseHUD.new()
    add_child(case_hud)
    case_hud.configure(self)

    root.hide()
    hint.hide()

    print("[Terminal] Interface initialized.")


func _current_terminal_source() -> String:
    return "esp32" if controls.current_mode == controls.ControlMode.PLAYER else "drone"


func can_open_terminal() -> bool:
    if desktop.desktop_open or inventory.inventory_open or sleep_service.sleeping:
        return false

    if controls.current_mode == controls.ControlMode.PLAYER:
        return inventory.has_equipment("board-001") and (terminal_open or player.controls_enabled)

    return (
        controls.current_mode == controls.ControlMode.DRONE
        and not drone.is_stored()
        and str(drone.call("get_aircraft_status")).to_upper() != "DESTROYED"
    )


func _input(event: InputEvent) -> void:
    if is_instance_valid(case_hud) and case_hud.is_choice_visible():
        return
    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    if terminal_open:
        if event.physical_keycode == KEY_F2:
            return
        if event.physical_keycode in [KEY_J, KEY_ESCAPE]:
            close_terminal()

        get_viewport().set_input_as_handled()
        return

    if event.physical_keycode == KEY_J:
        if can_open_terminal():
            open_terminal()
            get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
    if is_instance_valid(case_hud):
        case_hud.sync_context()
    hint.visible = (
        can_open_terminal()
        and not terminal_open
        and not scanner_hud.scanner.active
    )

    hint.text = "[ J ] TERMINAL ESP32" if _current_terminal_source() == "esp32" else "[ J ] TERMINAL DRONE"

    if terminal_open and (not can_open_terminal() or terminal_source != _current_terminal_source()):
        close_terminal()


func open_terminal() -> void:
    if terminal_open or not can_open_terminal():
        return

    terminal_open = true
    terminal_source = _current_terminal_source()
    previous_player_controls = player.controls_enabled

    previous_mouse_mode = Input.mouse_mode

    previous_control_input = (
        controls.is_processing_unhandled_key_input()
    )

    previous_drone_input = (
        drone.is_processing_unhandled_key_input()
    )

    controls.set_process_unhandled_key_input(false)

    if terminal_source == "esp32":
        player.set_controls_enabled(false)
    else:
        drone.set_controls_enabled(false)
    drone.set_process_unhandled_key_input(false)

    if scanner_hud.scanner.active:
        scanner_hud.close_scanner()

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    show_programs()
    root.show()
    if is_instance_valid(case_hud):
        case_hud.on_terminal_opened()


func close_terminal() -> void:
    if not terminal_open:
        return

    if residential_view:
        _disconnect_residential_explorer()
        clear_content()
        residential_view = false
    terminal_open = false
    root.hide()

    controls.set_process_unhandled_key_input(
        previous_control_input
    )

    drone.set_process_unhandled_key_input(
        previous_drone_input
    )

    if controls.current_mode == controls.ControlMode.DRONE:
        drone.set_controls_enabled(true)

    if terminal_source == "esp32" and controls.current_mode == controls.ControlMode.PLAYER:
        player.set_controls_enabled(previous_player_controls)
    terminal_source = ""

    Input.mouse_mode = previous_mouse_mode
    if is_instance_valid(case_hud):
        case_hud.on_terminal_closed()


func create_interface() -> void:
    hint = Label.new()

    hint.text = "[ J ] TERMINAL DRONE"

    hint.add_theme_color_override(
        "font_color", ACCENT
    )

    hint.add_theme_font_size_override(
        "font_size", 14
    )

    hint.position = Vector2(20, 310)
    hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

    add_child(hint)

    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var backdrop := ColorRect.new()
    backdrop.color = Color(0, 0, 0, 0.65)

    root.add_child(backdrop)

    backdrop.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()

    root.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var panel := PanelContainer.new()

    panel.custom_minimum_size = Vector2(600, 0)

    center.add_child(panel)

    var style := StyleBoxFlat.new()

    style.bg_color = BACKGROUND
    style.border_color = Color("#355b4c")
    style.set_border_width_all(1)
    style.set_corner_radius_all(12)

    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 18
    style.content_margin_bottom = 18

    panel.add_theme_stylebox_override(
        "panel", style
    )

    var layout := VBoxContainer.new()

    layout.add_theme_constant_override(
        "separation", 14
    )

    panel.add_child(layout)

    var top := HBoxContainer.new()
    layout.add_child(top)

    header = create_label(
        top,
        "TERMINAL DRONE",
        18,
        ACCENT
    )

    header.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    var close_button := create_button(
        top,
        "×",
        close_terminal
    )

    close_button.custom_minimum_size = Vector2(32, 32)

    close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

    close_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
    close_button.tooltip_text = "Fechar terminal"

    close_button.add_theme_font_size_override(
        "font_size", 24
    )

    for state in ["normal", "hover", "pressed", "disabled"]:
        var close_style := (
            close_button.get_theme_stylebox(state).duplicate()
            as StyleBoxFlat
        )

        close_style.set_corner_radius_all(4)

        close_style.content_margin_left = 0
        close_style.content_margin_right = 0
        close_style.content_margin_top = 0
        close_style.content_margin_bottom = 0

        close_button.add_theme_stylebox_override(
            state, close_style
        )

    layout.add_child(HSeparator.new())

    content = VBoxContainer.new()

    content.add_theme_constant_override(
        "separation", 12
    )

    layout.add_child(content)

    layout.add_child(HSeparator.new())

    create_label(
        layout,
        "[ J / ESC ] Fechar terminal",
        12,
        MUTED
    )


func clear_content() -> void:
    for child in content.get_children():
        content.remove_child(child)
        child.queue_free()


func show_programs() -> void:
    if residential_view:
        _disconnect_residential_explorer()
    residential_view = false
    clear_content()
    header.text = "TERMINAL ESP32" if terminal_source == "esp32" else "TERMINAL DRONE"
    var equipment := HBoxContainer.new()
    equipment.add_theme_constant_override("separation", 12)
    content.add_child(equipment)
    _terminal_icon(equipment, "cpu" if terminal_source == "esp32" else "drone")
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    equipment.add_child(info)
    create_label(info, "ESP32" if terminal_source == "esp32" else "Drone", 19, Color("#e2eaf0"))
    create_label(info, "Placa 001" if terminal_source == "esp32" else "Controle remoto", 12, MUTED)
    _terminal_badge(equipment, "Online", ACCENT, Color("#1c352e"))
    create_label(content, "PROGRAMAS INSTALADOS", 12, MUTED)
    for program in registry.get_programs():
        if terminal_source == "esp32" and program["id"] != "residence_trace":
            continue
        if program["id"] == JohnHacked.PROGRAM_ID:
            _program_card(program, launch_john_hacked, "eye")
        elif program["id"] == "residence_trace":
            _program_card(program, show_residential_trace, "radar")
        else:
            # Preserve visibility of any future registered programs.
            create_label(content, str(program["name"]), 18, ACCENT)
    var shell := create_label(content, "root@%s:~$ _" % ("esp32" if terminal_source == "esp32" else "drone"), 14, ACCENT)
    shell.add_theme_stylebox_override("normal", _terminal_style(Color("#080e12"), Color.TRANSPARENT, 7, 8))
    _terminal_mono(shell)


func launch_john_hacked() -> void:
    if terminal_source != "drone":
        return
    if introduction_read:
        show_john_hacked()
    else:
        show_introduction()


func show_introduction() -> void:
    clear_content()

    header.text = "VIGIA / DOCUMENTAÇÃO"

    create_label(
        content,
        "Entendendo redes falsas",
        24,
        ACCENT
    )

    var introduction := create_label(
        content,
        JohnHacked.INTRODUCTION.replace("JohnHacked", "Vigia").replace("JOHNHACKED", "VIGIA"),
        16,
        Color("#d1d5db")
    )

    introduction.custom_minimum_size.x = 520

    introduction.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    create_button(
        content,
        "Entendi - Continuar",
        finish_introduction
    )

    create_button(
        content,
        "Voltar",
        show_programs
    )


func finish_introduction() -> void:
    introduction_read = true
    show_john_hacked()


func show_john_hacked() -> void:
    clear_content()

    header.text = "VIGIA"

    create_label(
        content,
        "Monitoramento de redes virtuais / v0.1.0",
        13,
        MUTED
    )

    var operation = hacking_service.operation

    var information: Dictionary = operation.get_information()

    if operation.is_monitoring():
        create_label(
            content,
            "ESTADO: MONITORANDO",
            18,
            WARNING
        )

        create_label(
            content,
            "REDE: " + str(information["network_name"]),
            15,
            ACCENT
        )

        create_label(
            content,
            "Retorne na próxima noite.",
            16,
            Color.WHITE
        )

        create_button(
            content,
            "Cancelar operação",
            cancel_monitoring
        )

    elif operation.has_capture():
        create_label(
            content,
            "CAPTURADO",
            18,
            ACCENT
        )

        create_label(
            content,
            operation.get_filename(),
            16,
            Color.WHITE
        )

        create_label(
            content,
            "Recupere o drone e retorne à residência.",
            15,
            ACCENT
        )

    else:
        if int(information["state"]) == 3:
            create_label(
                content,
                "OPERAÇÃO INTERROMPIDA",
                16,
                WARNING
            )

        create_label(
            content,
            "REDES DISPONÍVEIS",
            13,
            MUTED
        )

        var networks: Array = (
            hacking_service.get_available_networks()
        )

        var selector := OptionButton.new()

        selector.custom_minimum_size.y = 36

        content.add_child(selector)

        var selected_index: int = -1

        for network in networks:
            selector.add_item(
                "%s - %.0f%%" % [
                    network["network_name"],
                    network["signal_percentage"]
                ]
            )

            var index := selector.item_count - 1

            selector.set_item_metadata(
                index,
                network["id"]
            )

            if network["id"] == selected_network_id:
                selected_index = index

        if selector.item_count == 0:
            selected_network_id = ""

            selector.add_item("Nenhuma rede detectada")
            selector.disabled = true

        else:
            if selected_index < 0:
                selected_index = 0

            selector.select(selected_index)

            selected_network_id = str(
                selector.get_item_metadata(selected_index)
            )

            selector.item_selected.connect(
                func(index: int) -> void:
                    selected_network_id = str(
                        selector.get_item_metadata(index)
                    )

                    call_deferred("show_john_hacked")
            )

        var conditions: Dictionary = (
            hacking_service.get_conditions(
                selected_network_id
            )
        )

        create_condition(
            "Drone disponível",
            conditions["deployed"]
        )

        create_condition(
            "Pousado e com motores desligados",
            conditions["stationary"]
        )

        create_condition(
            "Posicionado no telhado",
            conditions["rooftop"]
        )

        create_condition(
            "Rede compatível",
            conditions["network_valid"]
        )

        create_condition(
            "Sinal suficiente",
            float(conditions["signal"]) >= 0.4
        )

        var start_button := create_button(
            content,
            "Iniciar monitoramento",
            start_monitoring
        )

        start_button.disabled = not conditions["valid"]

        create_button(
            content,
            "Atualizar redes",
            show_john_hacked
        )

    create_button(
        content,
        "Documentação",
        show_introduction
    )

    create_button(
        content,
        "Voltar ao terminal",
        show_programs
    )


func create_condition(
    message: String,
    valid: bool
) -> void:
    create_label(
        content,
        ("[OK] " if valid else "[--] ") + message,
        14,
        ACCENT if valid else WARNING
    )


func start_monitoring() -> void:
    hacking_service.start_monitoring(
        selected_network_id
    )

    show_john_hacked()


func cancel_monitoring() -> void:
    hacking_service.cancel_monitoring()

    show_john_hacked()


func create_label(
    parent: Control,
    message: String,
    font_size: int,
    color: Color
) -> Label:
    var label := Label.new()

    label.text = message

    label.add_theme_color_override(
        "font_color", color
    )

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    parent.add_child(label)

    return label


func create_button(
    parent: Control,
    message: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = message
    button.custom_minimum_size.y = 36
    button.add_theme_font_size_override("font_size", 14)

    button.add_theme_color_override(
        "font_color", ACCENT
    )

    button.add_theme_color_override(
        "font_hover_color", Color.WHITE
    )

    for state in ["normal", "hover", "pressed", "disabled"]:
        var style := StyleBoxFlat.new()

        style.bg_color = Color("#203b34")
        style.set_corner_radius_all(8)
        style.border_color = Color("#355b4c")
        style.set_border_width_all(1)

        if state == "hover":
            style.bg_color = Color("#234438")

        elif state == "pressed":
            style.bg_color = Color("#315e4c")

        elif state == "disabled":
            style.bg_color = Color("#151b20")
            style.border_color = Color("#303940")

        button.add_theme_stylebox_override(
            state, style
        )

    if action.is_valid():
        button.pressed.connect(action)

    parent.add_child(button)

    return button

# Free-roam investigation uses the same terminal, not the corporate operation.
var residential_view := false
var residential_bound := false
var selected_residential_device := ""
const ResidentialExplorer = preload("res://scripts/ui/residential_device_explorer.gd")
const ResidentialRisk = preload("res://scripts/investigations/residential_suspicion.gd")

func show_residential_trace() -> void:
    residential_view = true
    clear_content()
    header.text = "RASTRO"
    var service = hacking_service.get("residential")
    if service == null:
        create_label(content, "Serviço inicializando.", 14, WARNING)
        _terminal_secondary(content, "Atualizar", show_residential_trace)
        _terminal_secondary(content, "Voltar ao terminal", show_programs)
        return
    var conditions: Dictionary = service.get_conditions(terminal_source)
    if not residential_bound:
        service.state_changed.connect(_residential_changed)
        residential_bound = true
    var state: int = int(service.state)
    match state:
        1:
            var card := _terminal_card(content)
            create_label(card, "COLETANDO EVIDÊNCIAS", 18, ACCENT)
            create_label(card, "Permaneça no alcance por 5 segundos.", 14, MUTED)
            create_button(card, "Cancelar", _cancel_residential_trace)
        2:
            var card := _terminal_card(content)
            create_label(card, "PACOTE DE EVIDÊNCIAS DISPONÍVEL", 18, ACCENT)
            var equipment := "ESP32" if str(service.completed_source) == "esp32" else "drone"
            create_label(card, "Conecte o %s ao computador e transfira o pacote." % equipment, 14, Color.WHITE)
        3:
            create_label(content, "Arquivo entregue à pasta Downloads.", 16, ACCENT)
        _:
            if not selected_residential_device.is_empty():
                for candidate in service.get_devices(terminal_source):
                    if str(candidate["id"]) == selected_residential_device and bool(candidate.get("accessible", false)) and service.can_explore_device(selected_residential_device, terminal_source):
                        var explorer := ResidentialExplorer.new()
                        content.add_child(explorer)
                        explorer.configure(service, candidate, terminal_source)
                        explorer.disconnect_requested.connect(_leave_residential_explorer)
                        return
                selected_residential_device = ""
            _rastro_network(service, conditions)
            return
    _terminal_secondary(content, "Voltar ao terminal", show_programs)


func _residential_changed() -> void:
    if terminal_open and residential_view:
        call_deferred("_refresh_residential_trace")

func _refresh_residential_trace() -> void:
    if terminal_open and residential_view:
        show_residential_trace()

func _connect_residential_trace() -> void:
    var service = hacking_service.get("residential")
    if service != null:
        service.connect_network(terminal_source)
        selected_residential_device = ""
    show_residential_trace()

func _select_residential_device(id: String) -> void:
    selected_residential_device = id
    show_residential_trace()

func _start_residential_trace(id: String) -> void:
    var service = hacking_service.get("residential")
    if service != null:
        service.start_capture(id, terminal_source)
    show_residential_trace()

func _cancel_residential_trace() -> void:
    var service = hacking_service.get("residential")
    if service != null:
        service.interrupt()
    show_residential_trace()

# Nogueira device scanner V2

func _disconnect_residential_explorer() -> void:
    var service = hacking_service.get("residential")
    if service != null:
        service.disconnect_explorer(terminal_source)
    selected_residential_device = ""

func _leave_residential_explorer() -> void:
    _disconnect_residential_explorer()
    show_residential_trace()

# Residential explorer UI V1

# Shared lightweight visual language for terminal and Rastro.
class TerminalGlyph extends Control:
    var kind := "radar"
    const C := Color("#7fffd0")
    func _draw() -> void:
        var p := size * 0.5
        match kind:
            "wifi":
                for r in [7.0, 13.0, 19.0]:
                    draw_arc(p + Vector2(0, 9), r, PI * 1.23, PI * 1.77, 20, C, 2.2, true)
                draw_circle(p + Vector2(0, 9), 2.2, C)
            "radar":
                draw_arc(p, 15, 0, TAU, 32, C, 1.8, true)
                draw_arc(p, 8, 0, TAU, 24, C, 1.5, true)
                draw_line(p, p + Vector2(11, -11), C, 2, true)
                draw_circle(p + Vector2(5, -6), 2, C)
            "eye":
                draw_polyline(PackedVector2Array([p+Vector2(-16,0), p+Vector2(-8,-8), p+Vector2(0,-11),p+Vector2(8,-8),p+Vector2(16,0),p+Vector2(8,8),p+Vector2(0,11),p+Vector2(-8,8),p+Vector2(-16,0)]), C, 2, true)
                draw_arc(p, 5, 0, TAU, 24, C, 2, true)
            "cpu":
                draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)), C, false, 2)
                draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)), C, false, 1.5)
                for d in [-5,0,5]:
                    draw_line(p+Vector2(d,-9),p+Vector2(d,-14),C,2)
                    draw_line(p+Vector2(d,9),p+Vector2(d,14),C,2)
                    draw_line(p+Vector2(-9,d),p+Vector2(-14,d),C,2)
                    draw_line(p+Vector2(9,d),p+Vector2(14,d),C,2)
            "drone":
                draw_line(p+Vector2(-11,-11),p+Vector2(11,11),C,2,true)
                draw_line(p+Vector2(-11,11),p+Vector2(11,-11),C,2,true)
                for offset in [Vector2(-11,-11),Vector2(11,-11),Vector2(-11,11),Vector2(11,11)]:
                    draw_arc(p+offset,4,0,TAU,16,C,1.5,true)
                draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),C,true)
            "phone":
                draw_rect(Rect2(p+Vector2(-6,-12),Vector2(12,24)),C,false,2)
                draw_line(p+Vector2(-2,8),p+Vector2(2,8),C,2)
            "pc":
                draw_rect(Rect2(p+Vector2(-13,-9),Vector2(26,17)),C,false,2)
                draw_line(p+Vector2(0,8),p+Vector2(0,12),C,2)
                draw_line(p+Vector2(-7,12),p+Vector2(7,12),C,2)

func _terminal_style(color: Color, border: Color, radius: int = 9, margin: int = 12) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = border
    style.set_border_width_all(0 if border == Color.TRANSPARENT else 1)
    style.set_corner_radius_all(radius)
    style.content_margin_left = margin
    style.content_margin_right = margin
    style.content_margin_top = margin
    style.content_margin_bottom = margin
    return style

func _terminal_card(parent: Control) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", _terminal_style(Color("#14242c"), Color("#30434a")))
    parent.add_child(panel)
    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", 7)
    panel.add_child(body)
    return body

func _terminal_icon(parent: Control, kind: String, extent: int = 44) -> void:
    var backing := PanelContainer.new()
    backing.custom_minimum_size = Vector2(extent, extent)
    backing.add_theme_stylebox_override("panel", _terminal_style(Color("#203a35"), Color.TRANSPARENT, 9, 0))
    parent.add_child(backing)
    var glyph := TerminalGlyph.new()
    glyph.kind = kind
    glyph.custom_minimum_size = Vector2(extent, extent)
    glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
    backing.add_child(glyph)

func _terminal_badge(parent: Control, value: String, color: Color, background: Color) -> Label:
    var label := create_label(parent, value, 12, color)
    label.add_theme_stylebox_override("normal", _terminal_style(background, Color.TRANSPARENT, 7, 6))
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return label

func _terminal_secondary(parent: Control, value: String, action: Callable) -> Button:
    var button := create_button(parent, value, action)
    button.add_theme_stylebox_override("normal", _terminal_style(Color("#0c151b"), Color("#30434a"), 8, 5))
    return button

func _terminal_mono(label: Label) -> void:
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
    label.add_theme_font_override("font", font)

func _program_card(program: Dictionary, action: Callable, glyph: String) -> void:
    var box := _terminal_card(content)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    box.add_child(row)
    _terminal_icon(row, glyph)
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.add_theme_constant_override("separation", 3)
    row.add_child(info)
    create_label(info, str(program["name"]), 21, ACCENT)
    var description := create_label(info, str(program["description"]), 14, Color("#d7e3ea"))
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    create_label(info, "v" + str(program["version"]), 12, MUTED)
    create_button(box, "Executar programa", action)

func _rastro_snapshot(conditions: Dictionary, connected: bool, devices: Array, state: int) -> String:
    return str([conditions.get("detected"), conditions.get("network_name"), conditions.get("investigation_unlocked"), conditions.get("vulnerability"), conditions.get("investigation_status"), connected, devices, state, conditions.get("suspicion", {}).get("blocked", false)])

func _rastro_network(service, conditions: Dictionary) -> void:
    var connected: bool = service.has_network_session(terminal_source)
    var devices: Array = service.get_devices(terminal_source) if connected else []
    var box := _terminal_card(content)
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 10)
    box.add_child(top)
    _terminal_icon(top, "wifi")
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(info)
    var detected := bool(conditions.get("detected", false))
    create_label(info, str(conditions.get("network_name", "")) if detected else "Nenhuma rede detectada", 20, ACCENT)
    create_label(info, "Rede residencial" if detected else "Buscando sinal...", 12, MUTED)
    _terminal_badge(top, "Conectado" if connected else "Desconectado", ACCENT if connected else MUTED, Color("#1c352e") if connected else Color("#23323c"))
    if detected:
        var unlocked := bool(conditions.get("investigation_unlocked", false))
        if unlocked:
            var profile := str(conditions.get("vulnerability", ""))
            if not profile.is_empty():
                var profile_color := WARNING if profile == "Vulnerável" else ACCENT
                _terminal_badge(box, "Segurança: " + profile, profile_color, Color("#2e2923"))
        else:
            create_label(box, str(conditions.get("investigation_status", "")), 13, WARNING)
    var metrics := HBoxContainer.new()
    box.add_child(metrics)
    var caption := create_label(metrics, "INTENSIDADE DO SINAL", 12, MUTED)
    caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var signal_text := create_label(metrics, "", 20, ACCENT)
    _terminal_mono(signal_text)
    var meter := ProgressBar.new()
    meter.custom_minimum_size.y = 6
    meter.show_percentage = false
    meter.max_value = 100
    meter.add_theme_stylebox_override("background", _terminal_style(Color("#293c42"), Color.TRANSPARENT, 4, 0))
    meter.add_theme_stylebox_override("fill", _terminal_style(ACCENT, Color.TRANSPARENT, 4, 0))
    box.add_child(meter)
    _rastro_signal(conditions, signal_text, meter)
    var risk_label := create_label(box, "", 13, ACCENT)
    var risk_meter := ProgressBar.new()
    risk_meter.max_value = 100
    risk_meter.show_percentage = false
    risk_meter.custom_minimum_size.y = 5
    risk_meter.add_theme_stylebox_override("background", _terminal_style(Color("#293c42"), Color.TRANSPARENT, 4, 0))
    risk_meter.add_theme_stylebox_override("fill", _terminal_style(ACCENT, Color.TRANSPARENT, 4, 0))
    box.add_child(risk_meter)
    _rastro_risk(conditions, risk_label, risk_meter)
    if not str(service.error).is_empty():
        var error_message := create_label(content, str(service.error), 13, WARNING)
        error_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var connect_button: Button
    if connected:
        create_label(content, "%d DISPOSITIVOS DETECTADOS" % devices.size(), 12, MUTED)
        for device in devices:
            _rastro_device_card(device)
        _terminal_secondary(content, "Desconectar da rede", _leave_residential_explorer)
    else:
        connect_button = create_button(content, "Conectar à rede", _connect_residential_trace)
        connect_button.disabled = not bool(conditions.get("valid", false))
    _terminal_secondary(content, "Voltar ao terminal", show_programs)
    # Only the visible network screen owns this timer. No per-frame rendering.
    if content.is_inside_tree():
        var snapshot := _rastro_snapshot(conditions, connected, devices, int(service.state))
        var refresh := Timer.new()
        refresh.wait_time = 1.0
        box.add_child(refresh)
        refresh.timeout.connect(func():
            if not terminal_open or not residential_view:
                refresh.stop()
                return
            if not is_instance_valid(service):
                refresh.stop()
                return
            var current: Dictionary = service.get_conditions(terminal_source)
            var active: bool = service.has_network_session(terminal_source)
            var visible_devices: Array = service.get_devices(terminal_source) if active else []
            if _rastro_snapshot(current, active, visible_devices, int(service.state)) != snapshot:
                refresh.stop()
                call_deferred("_refresh_residential_trace")
                return
            _rastro_signal(current, signal_text, meter)
            _rastro_risk(current, risk_label, risk_meter)
            if is_instance_valid(connect_button):
                connect_button.disabled = not bool(current.get("valid", false))
        )
        refresh.start()

func _rastro_signal(conditions: Dictionary, label: Label, meter: ProgressBar) -> void:
    var value := clampf(float(conditions.get("signal", 0.0)) * 100.0, 0.0, 100.0)
    label.text = "%.0f%%" % value
    meter.value = value

func _rastro_device_card(device: Dictionary) -> void:
    var id := str(device["id"])
    var title := str(device["name"])
    var ip := str(device.get("ip", ""))
    if not bool(device.get("accessible", false)):
        # A protected device is informational only; no access button.
        var locked := create_label(content, title + " | PROTEGIDO\n" + ip + "   •   Acesso bloqueado", 14, MUTED)
        locked.add_theme_stylebox_override("normal", _terminal_style(Color("#14242c"), Color("#30434a"), 9, 12))
        return
    var body := _terminal_card(content)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    body.add_child(row)
    _terminal_icon(row, "pc" if id.ends_with("_computer") else "phone", 38)
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(info)
    create_label(info, title, 15, Color("#e2eaf0"))
    var address := create_label(info, ip, 12, MUTED)
    _terminal_mono(address)
    _terminal_badge(row, "Vulnerável", WARNING, Color("#352b22"))
    var access := create_button(row, "Acessar", _select_residential_device.bind(id))
    access.custom_minimum_size.x = 90

# Aerovex terminal design V1

func _rastro_risk(conditions: Dictionary, label: Label, meter: ProgressBar) -> void:
    var risk: Dictionary = conditions.get("suspicion", {})
    var shown := bool(conditions.get("investigation_unlocked", false)) and bool(conditions.get("detected", false))
    label.visible = shown
    meter.visible = shown
    label.text = ResidentialRisk.caption(risk)
    var tint := ResidentialRisk.tint(risk)
    label.add_theme_color_override("font_color", tint)
    (meter.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = tint
    meter.value = float(risk.get("score", 0.0))

# Residential suspicion V1
# Investigation case HUD V1
