extends VBoxContainer
## Lightweight device navigator. No processing when this control is removed.
signal disconnect_requested

const MINT := Color("#7fffd0")
const INK := Color("#0e1920")
const TILE := Color("#17282f")
const MUTED := Color("#a3b5bd")
const WHITE := Color("#e2eaf0")
const WARN := Color("#ffb347")
const FOLDERS := ["Mensagens", "Fotografias", "Documentos", "Downloads"]

class Glyph extends Control:
    var kind := 0
    const C := Color("#7fffd0")
    func _draw() -> void:
        var p := size * 0.5
        match kind:
            0:
                draw_arc(p + Vector2(0, -2), 9.0, 0.1, TAU - 0.25, 24, C, 2.0, true)
                draw_polyline(PackedVector2Array([p + Vector2(-7, 4), p + Vector2(-10, 11), p + Vector2(-2, 7)]), C, 2.0, true)
            1:
                draw_rect(Rect2(p + Vector2(-10,-7), Vector2(18,16)), C, false, 2.0)
                draw_polyline(PackedVector2Array([p+Vector2(-8,5),p+Vector2(-3,0),p+Vector2(0,3),p+Vector2(4,-2),p+Vector2(7,2)]),C,2.0,true)
                draw_circle(p+Vector2(-4,-3), 1.5, C)
                draw_polyline(PackedVector2Array([p+Vector2(-5,-10),p+Vector2(11,-10),p+Vector2(11,4)]),C,2.0,true)
            2:
                draw_polyline(PackedVector2Array([p+Vector2(-10,8),p+Vector2(-10,-7),p+Vector2(-2,-7),p+Vector2(1,-3),p+Vector2(10,-3),p+Vector2(10,8),p+Vector2(-10,8)]),C,2.0,true)
            3:
                draw_line(p+Vector2(0,-10),p+Vector2(0,4),C,2.0,true)
                draw_polyline(PackedVector2Array([p+Vector2(-5,-1),p+Vector2(0,4),p+Vector2(5,-1)]),C,2.0,true)
                draw_polyline(PackedVector2Array([p+Vector2(-9,3),p+Vector2(-9,9),p+Vector2(9,9),p+Vector2(9,3)]),C,2.0,true)
            4:
                draw_rect(Rect2(p+Vector2(-6,-11),Vector2(12,22)),C,false,2.0)
                draw_line(p+Vector2(-2,7),p+Vector2(2,7),C,2.0,true)
            5:
                draw_rect(Rect2(p+Vector2(-12,-9),Vector2(24,15)),C,false,2.0)
                draw_line(p+Vector2(0,6),p+Vector2(0,11),C,2.0,true)
                draw_line(p+Vector2(-7,11),p+Vector2(7,11),C,2.0,true)
            6:
                draw_polyline(PackedVector2Array([p+Vector2(-7,-11), p+Vector2(2,-11), p+Vector2(8,-5), p+Vector2(8,11), p+Vector2(-7,11), p+Vector2(-7,-11)]), C, 1.8, true)
                draw_polyline(PackedVector2Array([p+Vector2(2,-11), p+Vector2(2,-5), p+Vector2(8,-5)]), C, 1.8, true)
                draw_line(p+Vector2(-3,0), p+Vector2(4,0), C, 1.5)
                draw_line(p+Vector2(-3,5), p+Vector2(4,5), C, 1.5)

const ResidentialRisk = preload("res://scripts/investigations/residential_suspicion.gd")
var suspicion_label: Label
var suspicion_meter: ProgressBar
var service
var device_id := ""
var source := ""
var records: Array[Dictionary] = []
var selected: Dictionary = {}
var folder := ""
var opened_file := ""
var opened_text := ""
var started_ms := 0
var connection_ok := false
var contents: VBoxContainer
var state_label: Label
var time_label: Label
var signal_label: Label
var meter: ProgressBar
var count_label: Label
var notice: Label
var copy_button: Button
var clock: Timer

func configure(svc, device: Dictionary, transport: String) -> void:
    service = svc
    device_id = str(device["id"])
    source = transport
    records = service.explorer_files(device_id, source)
    connection_ok = service.can_explore_device(device_id, source)
    started_ms = Time.get_ticks_msec()
    custom_minimum_size.x = 530.0
    add_theme_constant_override("separation", 9)

    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", _style(INK, Color("#31434a"), 12, 14))
    add_child(panel)
    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", 8)
    panel.add_child(body)
    var top := HBoxContainer.new()
    body.add_child(top)
    var glyph := Glyph.new()
    glyph.kind = 5 if device_id.ends_with("_computer") else 4
    glyph.custom_minimum_size = Vector2(30, 32)
    top.add_child(glyph)
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.add_theme_constant_override("separation", 2)
    top.add_child(info)
    _label(info, str(device["name"]), 17, MINT)
    _label(info, str(device["ip"]), 13, MUTED)
    state_label = _label(top, "Conectado", 13, MINT)
    var gap := Control.new()
    gap.custom_minimum_size.y = 4
    body.add_child(gap)
    var metrics := HBoxContainer.new()
    body.add_child(metrics)
    time_label = _label(metrics, "Tempo conectado: 00:00", 12, MUTED)
    time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    signal_label = _label(metrics, "Sinal: —", 12, MUTED)
    meter = ProgressBar.new()
    meter.custom_minimum_size.y = 4.0
    meter.show_percentage = false
    meter.max_value = 100
    meter.add_theme_stylebox_override("background", _style(Color("#304047"), Color.TRANSPARENT, 3, 0))
    meter.add_theme_stylebox_override("fill", _style(MINT, Color.TRANSPARENT, 3, 0))
    body.add_child(meter)
    suspicion_label = _label(body, "Suspeita: baixa", 12, MINT)
    suspicion_meter = ProgressBar.new()
    suspicion_meter.max_value = 100
    suspicion_meter.show_percentage = false
    suspicion_meter.custom_minimum_size.y = 5
    suspicion_meter.add_theme_stylebox_override("background", _style(Color("#304047"), Color.TRANSPARENT, 3, 0))
    suspicion_meter.add_theme_stylebox_override("fill", _style(MINT, Color.TRANSPARENT, 3, 0))
    body.add_child(suspicion_meter)
    contents = VBoxContainer.new()
    contents.add_theme_constant_override("separation", 5)
    body.add_child(contents)
    body.add_child(HSeparator.new())
    count_label = _label(body, "", 13, MUTED)
    notice = _label(body, "", 12, MUTED)
    notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    notice.hide()
    copy_button = _button(body, "Copiar arquivos selecionados", _copy, true)
    _button(body, "Desconectar", func(): disconnect_requested.emit())
    _render_folder()
    _tick()
    clock = Timer.new()
    clock.wait_time = 1.0
    clock.timeout.connect(_tick)
    add_child(clock)
    clock.start()

func _style(color: Color, border_color: Color, radius: int, margin: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = border_color
    style.set_border_width_all(0 if border_color == Color.TRANSPARENT else 1)
    style.set_corner_radius_all(radius)
    style.content_margin_left = margin
    style.content_margin_right = margin
    style.content_margin_top = margin
    style.content_margin_bottom = margin
    return style

func _label(parent: Control, value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_color_override("font_color", color)
    label.add_theme_font_size_override("font_size", font_size)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label

func _button(parent: Control, value: String, action: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = value
    button.custom_minimum_size.y = 33
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_color_override("font_color", WHITE)
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_stylebox_override("normal", _style(TILE if primary else INK, Color("#31434a"), 8, 3))
    button.add_theme_stylebox_override("hover", _style(Color("#254139"), MINT, 8, 3))
    button.add_theme_stylebox_override("pressed", _style(Color("#2b4a40"), MINT, 8, 3))
    button.add_theme_stylebox_override("disabled", _style(Color("#17242a"), Color.TRANSPARENT, 8, 3))
    parent.add_child(button)
    button.pressed.connect(action)
    return button

func _render_folder() -> void:
    for child in contents.get_children():
        contents.remove_child(child)
        child.queue_free()
    if not opened_file.is_empty() and connection_ok:
        _render_preview()
        _update_selection()
        return
    if folder.is_empty():
        var grid := GridContainer.new()
        grid.columns = 2
        grid.add_theme_constant_override("h_separation", 7)
        grid.add_theme_constant_override("v_separation", 7)
        contents.add_child(grid)
        for i in FOLDERS.size():
            var title: String = FOLDERS[i]
            var count := 0
            for row in records:
                if row["folder"] == title:
                    count += 1
            var tile := _button(grid, "", _open_folder.bind(title))
            tile.custom_minimum_size = Vector2(0, 94)
            tile.add_theme_stylebox_override("normal", _style(TILE, Color.TRANSPARENT, 7, 2))
            tile.tooltip_text = title
            var stack := VBoxContainer.new()
            stack.alignment = BoxContainer.ALIGNMENT_CENTER
            stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
            tile.add_child(stack)
            stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            stack.add_theme_constant_override("separation", 3)
            var glyph := Glyph.new()
            glyph.kind = i
            glyph.custom_minimum_size.y = 28
            glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
            stack.add_child(glyph)
            var name_label := _label(stack, title, 15, WHITE)
            name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            var total := _label(stack, "%d arquivo(s)" % count, 12, MUTED)
            total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    else:
        var nav := HBoxContainer.new()
        contents.add_child(nav)
        var back := _button(nav, "‹ Voltar", _open_folder.bind(""))
        back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        back.custom_minimum_size.x = 82
        var label := _label(nav, folder, 15, MINT)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var scroller := ScrollContainer.new()
        scroller.custom_minimum_size.y = 192
        scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        contents.add_child(scroller)
        var rows := VBoxContainer.new()
        rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroller.add_child(rows)
        for row in records:
            if row["folder"] != folder:
                continue
            _file_row(rows, row)
        if rows.get_child_count() == 0:
            _label(rows, "Pasta vazia.", 13, MUTED)
    _update_selection()

func _open_folder(value: String) -> void:
    opened_file = ""
    opened_text = ""
    folder = value
    _render_folder()

func _toggle(value: bool, id: String) -> void:
    if value:
        selected[id] = true
    else:
        selected.erase(id)
    _update_selection()

func _update_selection() -> void:
    count_label.text = "%d arquivo(s) selecionado(s) para coleta" % selected.size()
    if not opened_file.is_empty() and connection_ok:
        var already := bool(_file_record(opened_file).get("copied", false))
        copy_button.text = "Arquivo copiado" if already else "Copiar este arquivo"
        copy_button.disabled = already
    else:
        copy_button.text = "Copiar arquivos selecionados"
        copy_button.disabled = selected.is_empty() or not connection_ok

func _copy() -> void:
    if not connection_ok or not is_instance_valid(service):
        return
    var ids: Array = selected.keys()
    if not opened_file.is_empty():
        if bool(_file_record(opened_file).get("copied", false)):
            return
        ids = [opened_file]
    if ids.is_empty():
        return
    var result: Dictionary = service.copy_explorer_files(device_id, source, ids)
    for id in result.get("copied", []):
        selected.erase(id)
    var fresh: Array[Dictionary] = service.explorer_files(device_id, source)
    if not fresh.is_empty():
        records = fresh
    notice.text = "%d arquivo(s) copiado(s) para o equipamento." % result.get("copied", []).size()
    if not str(result.get("error", "")).is_empty():
        notice.text += " " + str(result["error"])
    notice.show()
    _render_folder()

func _tick() -> void:
    var was_connected := connection_ok
    connection_ok = is_instance_valid(service) and service.can_explore_device(device_id, source)
    var conditions: Dictionary = service.get_conditions(source) if is_instance_valid(service) else {}
    var risk: Dictionary = conditions.get("suspicion", {})
    suspicion_label.text = ResidentialRisk.caption(risk)
    var tint := ResidentialRisk.tint(risk)
    suspicion_label.add_theme_color_override("font_color", tint)
    (suspicion_meter.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = tint
    suspicion_meter.value = float(risk.get("score", 0.0))
    var seconds := int(risk.get("session_seconds", 0))
    time_label.text = "Tempo conectado: %02d:%02d" % [int(seconds / 60.0), seconds % 60]
    if connection_ok:
        var strength := float(conditions.get("signal", 0.0)) * 100.0
        signal_label.text = "Sinal: %.0f%%" % strength
        meter.value = strength
        state_label.text = "Conectado"
        state_label.modulate = Color.WHITE
    else:
        state_label.text = "Desconectado"
        state_label.modulate = WARN
        signal_label.text = "Sinal indisponível"
        meter.value = 0
        opened_file = ""
        opened_text = ""
        if is_instance_valid(clock):
            clock.stop()
    if was_connected != connection_ok:
        _render_folder()
    _update_selection()

func _file_size(value: int) -> String:
    if value < 1024:
        return "%d B" % maxi(0, value)
    return ("%.1f KB" % (float(value) / 1024.0)).replace(".", ",")

func _file_record(id: String) -> Dictionary:
    for item in records:
        if str(item["id"]) == id:
            return item
    return {}

func _file_row(parent: Container, data: Dictionary) -> void:
    var id := str(data["id"])
    var already := bool(data["copied"])
    var card := PanelContainer.new()
    var normal_style := _style(TILE, Color.TRANSPARENT, 7, 6)
    var selected_style := _style(Color("#1e3834"), MINT, 7, 6)
    card.add_theme_stylebox_override("panel", selected_style if selected.has(id) else normal_style)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(card)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 7)
    card.add_child(row)
    var check := CheckBox.new()
    check.tooltip_text = "Selecionar para cópia"
    check.button_pressed = selected.has(id)
    check.disabled = already or not connection_ok
    row.add_child(check)
    check.name = "Select_" + id
    check.toggled.connect(func(value: bool):
        _toggle(value, id)
        card.add_theme_stylebox_override("panel", selected_style if value else normal_style)
    )

    # Filename and checkbox share one selection action. Opening is independent.
    var file_button := _button(row, "", func():
        if connection_ok and not already:
            check.button_pressed = not check.button_pressed
    )
    file_button.name = "File_" + id
    file_button.custom_minimum_size.y = 43
    file_button.disabled = already or not connection_ok
    file_button.tooltip_text = "Arquivo já copiado" if already else "Selecionar ou desmarcar " + str(data["name"])
    file_button.add_theme_stylebox_override("normal", _style(Color.TRANSPARENT, Color.TRANSPARENT, 5, 3))
    var entry := HBoxContainer.new()
    entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
    file_button.add_child(entry)
    entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    entry.offset_left = 5
    entry.offset_right = -5
    entry.add_theme_constant_override("separation", 9)
    var glyph := Glyph.new()
    glyph.kind = 6
    glyph.custom_minimum_size = Vector2(26, 34)
    glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
    entry.add_child(glyph)
    var labels := VBoxContainer.new()
    labels.alignment = BoxContainer.ALIGNMENT_CENTER
    labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
    labels.add_theme_constant_override("separation", 1)
    entry.add_child(labels)
    var name_label := _label(labels, str(data["name"]), 14, WHITE)
    name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    _label(labels, _file_size(int(data.get("size_bytes", 0))) + ("  •  Copiado" if already else ""), 12, MINT if already else MUTED)

    var open_button := _button(row, "Abrir", _open_file.bind(id))
    open_button.name = "Open_" + id
    open_button.tooltip_text = "Visualizar " + str(data["name"])
    open_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    open_button.custom_minimum_size.x = 84
    open_button.disabled = not connection_ok

func _open_file(id: String) -> void:
    if not connection_ok or not is_instance_valid(service):
        return
    var data := _file_record(id)
    if data.is_empty():
        return
    var result: Dictionary = service.read_explorer_file(device_id, source, id)
    if not bool(result.get("success", false)):
        notice.text = str(result.get("error", "Arquivo indisponível."))
        notice.show()
        _tick()
        return
    opened_file = id
    opened_text = str(result["content"])
    notice.hide()
    _render_folder()

func _close_file() -> void:
    opened_file = ""
    opened_text = ""
    notice.hide()
    _render_folder()

func _render_preview() -> void:
    var data := _file_record(opened_file)
    var nav := HBoxContainer.new()
    contents.add_child(nav)
    var back := _button(nav, "‹ Voltar", _close_file)
    back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    back.custom_minimum_size.x = 82
    var filename := _label(nav, str(data.get("name", "")), 15, MINT)
    filename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    filename.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    var format_label := _label(contents, "TXT  •  " + _file_size(int(data.get("size_bytes", 0))), 12, MUTED)
    format_label.tooltip_text = "Visualização remota somente leitura"
    var viewer := TextEdit.new()
    viewer.name = "RemoteFilePreview"
    viewer.text = opened_text
    viewer.editable = false
    viewer.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    viewer.custom_minimum_size.y = 185
    viewer.add_theme_color_override("font_readonly_color", WHITE)
    viewer.add_theme_font_size_override("font_size", 15)
    viewer.add_theme_stylebox_override("read_only", _style(Color("#101e25"), Color("#30434a"), 8, 12))
    contents.add_child(viewer)

# Rastro file viewer V1

# Residential suspicion V1

# Rastro file selection V1
