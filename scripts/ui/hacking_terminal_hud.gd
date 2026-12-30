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
const BACKGROUND := Color("#080e13")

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

var root: Control
var content: VBoxContainer
var header: Label
var hint: Label


func _ready() -> void:
    layer = 8

    registry.register_program(
        JohnHacked.PROGRAM_ID,
        JohnHacked.DISPLAY_NAME,
        JohnHacked.DESCRIPTION,
        JohnHacked.VERSION
    )

    create_interface()

    root.hide()
    hint.hide()

    print("[Terminal] Interface initialized.")


func can_open_terminal() -> bool:
    return (
        controls.current_mode == controls.ControlMode.DRONE
        and not drone.is_stored()
        and not desktop.desktop_open
        and not inventory.inventory_open
        and not sleep_service.sleeping
        and str(drone.call("get_aircraft_status")).to_upper()
            != "DESTROYED"
    )


func _input(event: InputEvent) -> void:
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
    hint.visible = (
        can_open_terminal()
        and not terminal_open
        and not scanner_hud.scanner.active
    )

    if terminal_open and not can_open_terminal():
        close_terminal()


func open_terminal() -> void:
    if terminal_open or not can_open_terminal():
        return

    terminal_open = true

    previous_mouse_mode = Input.mouse_mode

    previous_control_input = (
        controls.is_processing_unhandled_key_input()
    )

    previous_drone_input = (
        drone.is_processing_unhandled_key_input()
    )

    controls.set_process_unhandled_key_input(false)

    drone.set_controls_enabled(false)
    drone.set_process_unhandled_key_input(false)

    if scanner_hud.scanner.active:
        scanner_hud.close_scanner()

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    show_programs()
    root.show()


func close_terminal() -> void:
    if not terminal_open:
        return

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

    Input.mouse_mode = previous_mouse_mode


func create_interface() -> void:
    hint = Label.new()

    hint.text = "[ J ] TERMINAL REMOTO"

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

    panel.custom_minimum_size = Vector2(580, 0)

    center.add_child(panel)

    var style := StyleBoxFlat.new()

    style.bg_color = BACKGROUND
    style.border_color = Color("#355b4c")
    style.set_border_width_all(1)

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
        "TERMINAL REMOTO",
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
    clear_content()

    header.text = "TERMINAL REMOTO"

    create_label(
        content,
        "PROGRAMAS INSTALADOS / %02d"
            % registry.get_program_count(),
        13,
        MUTED
    )

    for program in registry.get_programs():
        create_label(
            content,
            str(program["name"]),
            26,
            ACCENT
        )

        create_label(
            content,
            str(program["description"]),
            15,
            Color.WHITE
        )

        create_label(
            content,
            "v" + str(program["version"]),
            12,
            MUTED
        )

        if program["id"] == JohnHacked.PROGRAM_ID:
            create_button(
                content,
                "Executar programa",
                launch_john_hacked
            )

    create_label(
        content,
        "root@drone:~$ _",
        14,
        ACCENT
    )


func launch_john_hacked() -> void:
    if introduction_read:
        show_john_hacked()
    else:
        show_introduction()


func show_introduction() -> void:
    clear_content()

    header.text = "JOHNHACKED / DOCUMENTAÇÃO"

    create_label(
        content,
        "Entendendo redes falsas",
        24,
        ACCENT
    )

    var introduction := create_label(
        content,
        JohnHacked.INTRODUCTION,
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

    header.text = "JOHNHACKED"

    create_label(content, "JOHNHACKED", 30, ACCENT)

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

    button.add_theme_color_override(
        "font_color", ACCENT
    )

    button.add_theme_color_override(
        "font_hover_color", Color.WHITE
    )

    for state in ["normal", "hover", "pressed", "disabled"]:
        var style := StyleBoxFlat.new()

        style.bg_color = Color("#14231f")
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
