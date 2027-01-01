extends CanvasLayer

signal new_game_requested

const GREEN := Color("#39ff88")
const TEXT_COLOR := Color("#d4d9d7")
const BACKGROUND_PATH := "res://assets/menu/background.webp"

const EyeLogo = preload(
    "res://scripts/core/startup/global_network_globe.gd"
)

var root: Control
var content: VBoxContainer
var main_panel: VBoxContainer
var secondary_panel: VBoxContainer
var eye: Control

var starting := false
var first_button: Button

var eye_blink_timer: Timer
var eye_blink_tween: Tween


func _ready() -> void:
    layer = 900
    process_mode = Node.PROCESS_MODE_ALWAYS

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    build_interface()


func build_interface() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var background := ColorRect.new()
    background.color = Color("#101416")

    root.add_child(background)

    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    background.mouse_filter = Control.MOUSE_FILTER_IGNORE

    if ResourceLoader.exists(BACKGROUND_PATH):
        var image := TextureRect.new()

        image.texture = load(BACKGROUND_PATH) as Texture2D
        image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        image.stretch_mode = (
            TextureRect.STRETCH_KEEP_ASPECT_COVERED
        )

        root.add_child(image)

        image.set_anchors_and_offsets_preset(
            Control.PRESET_FULL_RECT
        )

        image.mouse_filter = Control.MOUSE_FILTER_IGNORE

        var overlay := ColorRect.new()
        overlay.color = Color(0.0, 0.0, 0.0, 0.58)

        root.add_child(overlay)

        overlay.set_anchors_and_offsets_preset(
            Control.PRESET_FULL_RECT
        )

        overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var circuits := preload(
        "res://scripts/ui/menu/circuit_background.gd"
    ).new()

    circuits.name = "CircuitBackground"
    root.add_child(circuits)

    circuits.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()

    root.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    content = VBoxContainer.new()

    content.custom_minimum_size.x = 360.0
    content.add_theme_constant_override(
        "separation", 12
    )

    center.add_child(content)

    eye = EyeLogo.new()
    content.add_child(eye)

    eye.call("set_loading_progress", 100.0)

    setup_eye_blink()

    main_panel = VBoxContainer.new()
    main_panel.add_theme_constant_override(
        "separation", 4
    )

    content.add_child(main_panel)

    first_button = add_menu_button(
        main_panel,
        "Novo jogo",
        start_new_game
    )

    var continue_button := add_menu_button(
        main_panel,
        "Continuar",
        func() -> void: pass
    )

    continue_button.disabled = true

    continue_button.tooltip_text = (
        "Nenhum salvamento disponível."
    )

    add_menu_button(
        main_panel,
        "Controles",
        show_controls
    )

    add_menu_button(
        main_panel,
        "Configurações",
        show_settings
    )

    add_menu_button(
        main_panel,
        "Créditos",
        show_credits
    )

    add_menu_button(
        main_panel,
        "Sair",
        func() -> void: get_tree().quit()
    )

    secondary_panel = VBoxContainer.new()

    secondary_panel.add_theme_constant_override(
        "separation", 8
    )

    content.add_child(secondary_panel)

    secondary_panel.hide()

    create_version_label()

    first_button.grab_focus()


func add_menu_button(
    parent: Control,
    title: String,
    callback: Callable
) -> Button:
    var button := Button.new()

    button.text = title
    button.flat = true
    button.custom_minimum_size.y = 38.0
    button.mouse_default_cursor_shape = (
        Control.CURSOR_POINTING_HAND
    )

    button.add_theme_font_size_override(
        "font_size", 21
    )

    button.add_theme_color_override(
        "font_color", TEXT_COLOR
    )

    button.add_theme_color_override(
        "font_hover_color", TEXT_COLOR
    )

    button.add_theme_color_override(
        "font_focus_color", GREEN
    )

    button.add_theme_color_override(
        "font_pressed_color", GREEN
    )

    button.add_theme_color_override(
        "font_disabled_color",
        Color("#49534f")
    )

    for style in [
        "normal", "hover", "pressed",
        "focus", "disabled"
    ]:
        button.add_theme_stylebox_override(
            style, StyleBoxEmpty.new()
        )

    parent.add_child(button)

    button.pressed.connect(callback)

    button.mouse_entered.connect(
        func() -> void:
            if not button.disabled:
                button.grab_focus()
    )

    button.focus_entered.connect(
        func() -> void:
            button.text = "›   " + title + "   ‹"
    )

    button.focus_exited.connect(
        func() -> void:
            button.text = title
    )

    return button


func open_secondary(title: String) -> void:
    stop_eye_blink()
    main_panel.hide()
    eye.hide()

    for child in secondary_panel.get_children():
        secondary_panel.remove_child(child)
        child.queue_free()

    secondary_panel.show()

    var heading := Label.new()

    heading.text = title

    heading.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    heading.add_theme_font_size_override(
        "font_size", 26
    )

    heading.add_theme_color_override(
        "font_color", GREEN
    )

    secondary_panel.add_child(heading)


func add_control_row(
    key: String,
    description: String
) -> void:
    var row := HBoxContainer.new()

    row.custom_minimum_size.x = 440.0

    secondary_panel.add_child(row)

    var key_label := Label.new()

    key_label.text = key
    key_label.custom_minimum_size.x = 140.0

    key_label.add_theme_color_override(
        "font_color", GREEN
    )

    row.add_child(key_label)

    var description_label := Label.new()

    description_label.text = description

    description_label.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    row.add_child(description_label)


func show_controls() -> void:
    open_secondary("Controles")

    add_menu_button(
        secondary_panel,
        "Personagem",
        show_player_controls
    ).grab_focus()

    add_menu_button(
        secondary_panel,
        "Drone",
        show_drone_controls
    )

    add_menu_button(
        secondary_panel,
        "Voltar",
        show_main_panel
    )


func show_player_controls() -> void:
    open_secondary("Personagem")

    add_control_row("W A S D", "Movimentação")
    add_control_row("Mouse", "Olhar ao redor")
    add_control_row("Shift", "Correr")
    add_control_row("Espaço", "Pular")
    add_control_row("E", "Interagir")
    add_control_row("V", "Alternar controle")
    add_control_row("Tab", "Inventário")
    add_control_row("F1", "Missões")

    add_menu_button(
        secondary_panel,
        "Voltar",
        show_controls
    ).grab_focus()


func show_drone_controls() -> void:
    open_secondary("Drone")

    add_control_row("W A S D", "Movimentação")
    add_control_row("Espaço", "Subir")
    add_control_row("Shift", "Descer")
    add_control_row("Q / E", "Rotacionar")
    add_control_row("C", "Alternar câmera")
    add_control_row("Home", "Retorno automático")
    add_control_row("J", "Terminal")
    add_control_row("H", "Scanner de rede")
    add_control_row("V", "Voltar ao personagem")

    add_menu_button(
        secondary_panel,
        "Voltar",
        show_controls
    ).grab_focus()


func show_settings() -> void:
    open_secondary("Configurações")

    var volume_label := Label.new()
    volume_label.text = "Volume geral"

    secondary_panel.add_child(volume_label)

    var volume := HSlider.new()

    volume.min_value = 0.0
    volume.max_value = 100.0
    volume.step = 1.0

    volume.custom_minimum_size.x = 360.0

    var master := AudioServer.get_bus_index("Master")

    volume.value = (
        db_to_linear(
            AudioServer.get_bus_volume_db(master)
        ) * 100.0
    )

    secondary_panel.add_child(volume)

    volume.value_changed.connect(
        func(value: float) -> void:
            AudioServer.set_bus_mute(
                master, value <= 0.0
            )

            AudioServer.set_bus_volume_db(
                master,
                linear_to_db(
                    maxf(value / 100.0, 0.0001)
                )
            )
    )

    var fullscreen := CheckButton.new()

    fullscreen.text = "Tela cheia"

    fullscreen.button_pressed = (
        DisplayServer.window_get_mode()
        == DisplayServer.WINDOW_MODE_FULLSCREEN
    )

    secondary_panel.add_child(fullscreen)

    fullscreen.toggled.connect(
        func(enabled: bool) -> void:
            DisplayServer.window_set_mode(
                DisplayServer.WINDOW_MODE_FULLSCREEN
                if enabled
                else DisplayServer.WINDOW_MODE_WINDOWED
            )
    )

    add_menu_button(
        secondary_panel,
        "Voltar",
        show_main_panel
    ).grab_focus()


func show_credits() -> void:
    open_secondary("CRÉDITOS")

    var heading := secondary_panel.get_child(0) as Label
    heading.add_theme_font_size_override("font_size", 18)
    heading.add_theme_color_override(
        "font_color", Color("#82928a")
    )

    var separator := Control.new()
    separator.custom_minimum_size.y = 18.0
    secondary_panel.add_child(separator)

    var label := Label.new()
    label.text = "Desenvolvimento independente"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override(
        "font_color", TEXT_COLOR
    )
    secondary_panel.add_child(label)

    var author_description := Label.new()
    author_description.text = "Planejado e desenvolvido por"
    author_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    author_description.add_theme_font_size_override("font_size", 16)
    author_description.add_theme_color_override(
        "font_color", Color("#929e98")
    )
    secondary_panel.add_child(author_description)

    var author := Label.new()
    author.text = "João Vitor"
    author.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    author.add_theme_font_size_override("font_size", 36)
    author.add_theme_color_override("font_color", GREEN)
    secondary_panel.add_child(author)

    var spacer := Control.new()
    spacer.custom_minimum_size.y = 40.0
    secondary_panel.add_child(spacer)

    var back := add_menu_button(
        secondary_panel,
        "Voltar",
        show_main_panel
    )

    back.add_theme_font_size_override("font_size", 18)
    back.add_theme_color_override("font_focus_color", TEXT_COLOR)
    back.add_theme_color_override("font_hover_color", GREEN)
    back.grab_focus()


func show_main_panel() -> void:
    secondary_panel.hide()
    eye.show()
    main_panel.show()

    reopen_eye()

    first_button.grab_focus()


func start_new_game() -> void:
    if starting:
        return

    starting = true

    stop_eye_blink()

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    for button in main_panel.get_children():
        if button is Button:
            button.disabled = true

    var closing := create_tween()

    closing.tween_property(
        eye,
        "eye_openness",
        0.0,
        0.45
    ).set_trans(Tween.TRANS_SINE).set_ease(
        Tween.EASE_IN_OUT
    )

    await closing.finished

    var fade := create_tween()

    fade.tween_property(
        root,
        "modulate:a",
        0.0,
        0.35
    )

    await fade.finished

    new_game_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
    if starting:
        return

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.keycode == KEY_ESCAPE:
                if secondary_panel.visible:
                    show_main_panel()

                    get_viewport().set_input_as_handled()


func setup_eye_blink() -> void:
    eye_blink_timer = Timer.new()
    eye_blink_timer.name = "MenuEyeBlinkTimer"
    eye_blink_timer.one_shot = true
    eye_blink_timer.timeout.connect(blink_eye)

    add_child(eye_blink_timer)

    schedule_eye_blink()


func schedule_eye_blink() -> void:
    if starting or not eye.is_visible_in_tree():
        return

    eye_blink_timer.start(
        randf_range(4.0, 9.0)
    )


func stop_eye_blink() -> void:
    if is_instance_valid(eye_blink_timer):
        eye_blink_timer.stop()

    if eye_blink_tween != null:
        if eye_blink_tween.is_valid():
            eye_blink_tween.kill()

    eye_blink_tween = null


func blink_eye() -> void:
    if starting or not eye.is_visible_in_tree():
        return

    stop_eye_blink()

    eye_blink_tween = create_tween()

    eye_blink_tween.tween_property(
        eye,
        "eye_openness",
        0.0,
        0.14
    ).set_trans(Tween.TRANS_SINE).set_ease(
        Tween.EASE_IN
    )

    eye_blink_tween.tween_interval(0.06)

    eye_blink_tween.tween_property(
        eye,
        "eye_openness",
        1.0,
        0.20
    ).set_trans(Tween.TRANS_SINE).set_ease(
        Tween.EASE_OUT
    )

    eye_blink_tween.finished.connect(
        schedule_eye_blink,
        CONNECT_ONE_SHOT
    )


func reopen_eye() -> void:
    stop_eye_blink()

    eye.set("eye_openness", 0.0)

    eye_blink_tween = create_tween()

    eye_blink_tween.tween_property(
        eye,
        "eye_openness",
        1.0,
        0.35
    ).set_trans(Tween.TRANS_SINE).set_ease(
        Tween.EASE_OUT
    )

    eye_blink_tween.finished.connect(
        schedule_eye_blink,
        CONNECT_ONE_SHOT
    )


func create_version_label() -> void:
    var version := Label.new()
    version.name = "VersionLabel"

    var project_version := str(
        ProjectSettings.get_setting(
            "application/config/version", ""
        )
    ).strip_edges()

    if project_version.is_empty():
        project_version = "0.1.0"

    if not project_version.begins_with("v"):
        project_version = "v" + project_version

    version.text = project_version + " — GENESIS"

    version.add_theme_font_size_override(
        "font_size", 13
    )

    version.add_theme_color_override(
        "font_color", Color("#718478")
    )

    version.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    root.add_child(version)

    version.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )

    version.offset_left = 24.0
    version.offset_top = -38.0
    version.offset_right = 260.0
    version.offset_bottom = -16.0
