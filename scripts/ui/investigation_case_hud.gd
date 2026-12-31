extends CanvasLayer
## Records the final choice and closes the case; no wallet or narrative consequences.
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const MINT := Color("#7fffd0")
const INK := Color("#101b22")
const TILE := Color("#17282f")
const MUTED := Color("#a3b5bd")
const WHITE := Color("#e2eaf0")
const WARNING := Color("#ffb347")
const CASES := {"residence_a": {"title":"Família Nogueira", "ssid":"CasaDosNogueira"}}
const OPTIONS := [
    ["offer_assistance", "Oferecer assistência", "Entrar em contato com os moradores e oferecer ajuda para proteger seus dispositivos.", "shield"],
    ["ignore", "Ignorar", "Encerrar a investigação sem utilizar as informações.", "eye"],
    ["sell", "Vender informações", "Utilizar as informações em uma negociação clandestina.", "wallet"],
    ["blackmail", "Chantagear Eduardo", "Utilizar as informações para pressionar Eduardo.", "lock"]
]

class Glyph extends Control:
    var kind := "home"
    func _draw() -> void:
        var p := size * 0.5
        var c := Color("#7fffd0")
        match kind:
            "fingerprint":
                for r in [4.0, 7.0, 10.0]:
                    draw_arc(p, r, -PI * 0.9, PI * 0.38, 21, c, 1.5, true)
                draw_line(p + Vector2(-3, 4), p + Vector2(-5, 9), c, 1.5, true)
            "home":
                draw_polyline(PackedVector2Array([p+Vector2(-9,-1),p+Vector2(0,-9),p+Vector2(9,-1),p+Vector2(7,-1),p+Vector2(7,8),p+Vector2(2,8),p+Vector2(2,2),p+Vector2(-2,2),p+Vector2(-2,8),p+Vector2(-7,8),p+Vector2(-7,-1)]), c, 1.5, true)
            "shield":
                draw_polyline(PackedVector2Array([p+Vector2(-7,-6),p+Vector2(0,-9),p+Vector2(7,-6),p+Vector2(6,3),p+Vector2(0,9),p+Vector2(-6,3),p+Vector2(-7,-6)]), c, 1.6, true)
                draw_polyline(PackedVector2Array([p+Vector2(-3,0),p+Vector2(-1,3),p+Vector2(4,-3)]), c, 1.5, true)
            "eye":
                draw_polyline(PackedVector2Array([p+Vector2(-9,0),p+Vector2(-5,-5),p+Vector2(0,-7),p+Vector2(5,-5),p+Vector2(9,0),p+Vector2(5,5),p+Vector2(0,7),p+Vector2(-5,5),p+Vector2(-9,0)]), c, 1.5, true)
                draw_line(p+Vector2(-9,-8),p+Vector2(9,8),c,1.8,true)
            "wallet":
                draw_rect(Rect2(p-Vector2(8,6),Vector2(16,12)),c,false,1.6)
                draw_rect(Rect2(p+Vector2(2,-2),Vector2(6,4)),c,false,1.5)
            "lock":
                draw_arc(p+Vector2(0,-2),5,PI,TAU,16,c,1.6,true)
                draw_rect(Rect2(p-Vector2(7,1),Vector2(14,10)),c,false,1.6)
                draw_circle(p+Vector2(0,3),1.3,c)

var terminal
var active_case := ""
var draft_choice := ""
var selected_choice := ""
var pending_case := ""
var card: PanelContainer
var overlay: Control
var confirm_button: Button
var option_buttons: Array[Button] = []
var option_marks: Array[Label] = []
var option_styles: Array[StyleBoxFlat] = []
var reason_label: Label
var draft_label: Label
var owns_controls := false
var previous_mouse: Input.MouseMode
var previous_mode: int
var previous_player_controls := true
var previous_drone_controls := true
var previous_control_input := true
var previous_drone_input := true

func configure(owner_terminal) -> void:
    terminal = owner_terminal
    layer = 17
    set_process_input(false)
    _build_case_card()
    _build_decision_overlay()
    add_to_group("investigation_case_hud")

func _style(bg: Color, border: Color, radius: int = 8, margin: int = 10) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.border_color = border
    style.set_border_width_all(1 if border != Color.TRANSPARENT else 0)
    style.set_corner_radius_all(radius)
    style.content_margin_left = margin
    style.content_margin_right = margin
    style.content_margin_top = margin
    style.content_margin_bottom = margin
    return style

func _label(parent: Control, value: String, px: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", px)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label

func _glyph(parent: Control, kind: String) -> void:
    var icon := Glyph.new()
    icon.kind = kind
    icon.custom_minimum_size = Vector2(22, 25)
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(icon)

func _button(parent: Container, text: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 35
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_color_override("font_color", MINT if primary else WHITE)
    button.add_theme_font_size_override("font_size", 14)
    button.add_theme_stylebox_override("normal", _style(Color("#214039") if primary else INK, Color("#38534d"), 8, 6))
    button.add_theme_stylebox_override("hover", _style(Color("#254139"), MINT, 8, 6))
    button.add_theme_stylebox_override("pressed", _style(Color("#2b4a40"), MINT, 8, 6))
    button.add_theme_stylebox_override("disabled", _style(Color("#243038"), Color.TRANSPARENT, 8, 6))
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _build_case_card() -> void:
    card = PanelContainer.new()
    card.name = "InvestigationStatus"
    add_child(card)
    # Investigation layout V2
    card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    card.grow_vertical = Control.GROW_DIRECTION_BEGIN
    card.offset_left = -302
    card.offset_right = -16
    card.offset_top = -112
    card.offset_bottom = -16
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_theme_stylebox_override("panel", _style(INK, Color("#31434a"), 10, 8))
    var body := VBoxContainer.new()
    body.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_theme_constant_override("separation", 5)
    card.add_child(body)
    var title := HBoxContainer.new()
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_child(title)
    _glyph(title, "fingerprint")
    _label(title, "Investigações", 16, MINT)
    var panel := PanelContainer.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_theme_stylebox_override("panel", _style(TILE, Color.TRANSPARENT, 7, 6))
    body.add_child(panel)
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(row)
    _glyph(row, "home")
    var info := VBoxContainer.new()
    info.mouse_filter = Control.MOUSE_FILTER_IGNORE
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(info)
    _label(info, "Família Nogueira", 14, WHITE)
    _label(info, "CasaDosNogueira", 11, MUTED)
    var status := _label(row, "Em andamento", 11, WARNING)
    status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    draft_label = _label(body, "", 12, MUTED)
    draft_label.hide()
    card.hide()

func _build_decision_overlay() -> void:
    overlay = Control.new()
    overlay.name = "InvestigationChoices"
    add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.65)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    overlay.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size.x = 590
    panel.add_theme_stylebox_override("panel", _style(INK, Color("#31434a"), 12, 17))
    center.add_child(panel)
    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", 9)
    panel.add_child(body)
    _label(body, "Família Nogueira", 21, MINT)
    reason_label = _label(body, "Investigação em andamento", 12, MUTED)
    body.add_child(HSeparator.new())
    _label(body, "O que você pretende fazer com as informações coletadas?", 15, WHITE)
    # Investigation option rendering V3: independent background and text.
    for i in OPTIONS.size():
        var item: Array = OPTIONS[i]
        var slot := MarginContainer.new()
        slot.name = "DecisionSlot_" + str(item[0])
        slot.custom_minimum_size = Vector2(555, 80 if i == 0 else 64)
        slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        body.add_child(slot)

        var row := Button.new()
        row.name = "Decision_" + str(item[0])
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.size_flags_vertical = Control.SIZE_EXPAND_FILL
        row.add_theme_stylebox_override("hover", _style(Color("#254139"), MINT, 9, 8))
        row.add_theme_stylebox_override("pressed", _style(Color("#254139"), MINT, 9, 8))
        var normal := _style(TILE, Color("#2b3c47"), 9, 8)
        option_styles.append(normal)
        row.add_theme_stylebox_override("normal", normal)
        slot.add_child(row)
        row.pressed.connect(_select_choice.bind(str(item[0])))

        # Labels and icons are deliberately NOT children of the Button.
        # The container owns the geometry; the sibling foreground stays above
        # all button states and does not intercept click/hover events.
        var padding := MarginContainer.new()
        padding.name = "DecisionContent"
        padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
        padding.z_index = 1
        padding.add_theme_constant_override("margin_left", 10)
        padding.add_theme_constant_override("margin_right", 10)
        padding.add_theme_constant_override("margin_top", 7)
        padding.add_theme_constant_override("margin_bottom", 7)
        slot.add_child(padding)

        var layout := HBoxContainer.new()
        layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
        padding.add_child(layout)
        _glyph(layout, str(item[3]))
        var info := VBoxContainer.new()
        info.mouse_filter = Control.MOUSE_FILTER_IGNORE
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        info.alignment = BoxContainer.ALIGNMENT_CENTER
        info.add_theme_constant_override("separation", 2)
        layout.add_child(info)
        _label(info, str(item[1]), 15, WHITE)
        var description := str(item[2])
        # Explicit break at fixed panel width avoids autowrap sizing races.
        if str(item[0]) == "offer_assistance":
            description = description.replace("seus dispositivos.", "seus\ndispositivos.")
        var desc := _label(info, description, 12, MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_OFF
        var mark := _label(layout, "○", 21, MUTED)
        mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        option_marks.append(mark)
        option_buttons.append(row)
    confirm_button = _button(body, "Confirmar decisão", _confirm_selection, true)
    confirm_button.disabled = true
    _button(body, "Continuar investigando", _dismiss)
    overlay.hide()

func show_case(case_id: String) -> void:
    if not CASES.has(case_id) or Markers.is_finished(case_id):
        return
    active_case = case_id
    card.show()

func hide_case(case_id: String) -> void:
    if active_case == case_id:
        active_case = ""
        pending_case = ""
        card.hide()
        _dismiss()

func on_residential_connected(case_id: String) -> void:
    pending_case = ""
    if overlay.visible:
        _dismiss()
    show_case(case_id)

func on_residential_disconnected(case_id: String, reason: String) -> void:
    if not CASES.has(case_id) or Markers.is_finished(case_id):
        return
    show_case(case_id)
    pending_case = case_id
    reason_label.text = "Conexão encerrada" if reason == "disconnected" else ("Atividade detectada" if reason == "detected" else "Sinal perdido")
    _show_pending()

func _can_show() -> bool:
    return is_instance_valid(terminal) and not terminal.desktop.desktop_open and not terminal.inventory.inventory_open and not terminal.sleep_service.sleeping

func _show_pending() -> void:
    if pending_case.is_empty() or not _can_show() or overlay.visible:
        return
    pending_case = ""
    selected_choice = ""
    _refresh_selection()
    if not terminal.terminal_open:
        _lock_world()
    overlay.show()
    set_process_input(true)

func sync_context() -> void:
    if active_case.is_empty() and pending_case.is_empty():
        return
    var available := _can_show()
    if card.visible != (available and not active_case.is_empty()):
        card.visible = available and not active_case.is_empty()
    if not available and overlay.visible:
        pending_case = active_case
        _dismiss()
    elif available and not pending_case.is_empty():
        _show_pending()

func on_terminal_opened() -> void:
    _show_pending()

func on_terminal_closed() -> void:
    if overlay.visible:
        if not _can_show():
            pending_case = active_case
            _dismiss()
        elif not owns_controls:
            _lock_world()
    else:
        _show_pending()

func is_choice_visible() -> bool:
    return is_instance_valid(overlay) and overlay.visible

func _select_choice(id: String) -> void:
    if not is_choice_visible():
        return
    selected_choice = id
    _refresh_selection()

func _refresh_selection() -> void:
    for i in option_buttons.size():
        var chosen := str(OPTIONS[i][0]) == selected_choice
        option_marks[i].text = "●" if chosen else "○"
        option_marks[i].add_theme_color_override("font_color", MINT if chosen else MUTED)
        option_styles[i].bg_color = Color("#203b35") if chosen else TILE
        option_styles[i].border_color = MINT if chosen else Color("#2b3c47")
    confirm_button.disabled = selected_choice.is_empty()

func _confirm_selection() -> void:
    if selected_choice.is_empty() or not is_choice_visible():
        return
    # Confirmed investigation decision V1
    var case_id := active_case
    if not CASES.has(case_id):
        return
    if Markers.is_finished(case_id):
        hide_case(case_id)
        return
    if not Markers.confirm_case_decision(case_id, selected_choice):
        reason_label.text = "Não foi possível confirmar a decisão. Tente novamente."
        return
    draft_choice = ""
    selected_choice = ""
    draft_label.hide()
    _refresh_selection()
    # Existing invalidation stops the minimap animation and redraws immediately.
    get_tree().call_group("investigation_marker_renderers", "_on_investigation_marker_changed", case_id)
    hide_case(case_id)
    # Return to the world if this decision was made over the residential terminal.
    if is_instance_valid(terminal) and terminal.terminal_open and terminal.has_method("close_terminal"):
        if bool(terminal.get("residential_view")):
            terminal.close_terminal()

func _dismiss() -> void:
    if not is_instance_valid(overlay):
        return
    overlay.hide()
    set_process_input(false)
    _restore_world()

func _lock_world() -> void:
    if owns_controls:
        return
    owns_controls = true
    previous_mouse = Input.mouse_mode
    previous_mode = int(terminal.controls.current_mode)
    previous_player_controls = bool(terminal.player.controls_enabled)
    var drone_enabled = terminal.drone.get("controls_enabled")
    previous_drone_controls = true if drone_enabled == null else bool(drone_enabled)
    previous_control_input = terminal.controls.is_processing_unhandled_key_input()
    previous_drone_input = terminal.drone.is_processing_unhandled_key_input()
    terminal.controls.set_process_unhandled_key_input(false)
    terminal.drone.set_process_unhandled_key_input(false)
    if terminal.controls.current_mode == terminal.controls.ControlMode.PLAYER:
        terminal.player.set_controls_enabled(false)
    else:
        terminal.drone.set_controls_enabled(false)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _restore_world() -> void:
    if not owns_controls:
        return
    owns_controls = false
    if not is_instance_valid(terminal):
        return
    # Never override a new mode or an already opened desktop/modal.
    terminal.controls.set_process_unhandled_key_input(previous_control_input)
    terminal.drone.set_process_unhandled_key_input(previous_drone_input)
    if int(terminal.controls.current_mode) == previous_mode and _can_show() and not terminal.terminal_open:
        if terminal.controls.current_mode == terminal.controls.ControlMode.PLAYER:
            terminal.player.set_controls_enabled(previous_player_controls)
        else:
            terminal.drone.set_controls_enabled(previous_drone_controls)
        Input.mouse_mode = previous_mouse

func _input(event: InputEvent) -> void:
    if not is_choice_visible() or not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.physical_keycode:
        KEY_ESCAPE, KEY_J:
            _dismiss()
        KEY_1, KEY_2, KEY_3, KEY_4:
            _select_choice(str(OPTIONS[event.physical_keycode - KEY_1][0]))
        KEY_ENTER, KEY_KP_ENTER:
            _confirm_selection()
    get_viewport().set_input_as_handled()

func _exit_tree() -> void:
    _restore_world()
