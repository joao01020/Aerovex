extends PanelContainer

const DesktopTheme = preload("res://scripts/computer/desktop_theme.gd")

signal document_closed

var filesystem
var desktop_root: Control
var document_path: String = ""
var baseline: String = ""
var pending_path: String = ""
var pending_action: String = ""
var maximized: bool = false
var dragging: bool = false
var restore_rect: Rect2
var title_label: Label
var status_label: Label
var editor: TextEdit
var prompt: VBoxContainer
var prompt_label: Label
var maximize_button: Button


func initialize(fs, host: Control) -> void:
    filesystem = fs
    desktop_root = host
    name = "NotepadWindow"
    add_theme_stylebox_override("panel", DesktopTheme.panel_style())
    custom_minimum_size = Vector2(360, 260)

    var layout := VBoxContainer.new()
    add_child(layout)
    layout.add_theme_constant_override("separation", 6)

    var titlebar := HBoxContainer.new()
    layout.add_child(titlebar)
    titlebar.mouse_filter = Control.MOUSE_FILTER_STOP
    titlebar.gui_input.connect(on_titlebar_input)

    title_label = Label.new()
    title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    title_label.add_theme_font_size_override("font_size", 18)
    titlebar.add_child(title_label)
    titlebar.add_child(make_button("-", "Minimizar", minimize_window))
    maximize_button = make_button("[]", "Maximizar / Restaurar", toggle_maximize)
    titlebar.add_child(maximize_button)
    titlebar.add_child(make_button("X", "Fechar", request_close))

    layout.add_child(HSeparator.new())
    var toolbar := HBoxContainer.new()
    layout.add_child(toolbar)
    toolbar.add_child(make_button("Salvar", "Ctrl+S", save_document))

    editor = TextEdit.new()
    editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
    editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    editor.add_theme_font_size_override("font_size", 16)
    editor.text_changed.connect(update_title)
    layout.add_child(editor)

    prompt = VBoxContainer.new()
    layout.add_child(prompt)
    prompt_label = Label.new()
    prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    prompt.add_child(prompt_label)
    var options := HBoxContainer.new()
    prompt.add_child(options)
    options.add_child(make_button("Salvar", "Salvar alterações", resolve_pending.bind("save")))
    options.add_child(make_button("Descartar", "Não salvar", resolve_pending.bind("discard")))
    options.add_child(make_button("Cancelar", "Continuar editando", resolve_pending.bind("cancel")))
    prompt.hide()

    status_label = Label.new()
    status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    status_label.modulate = Color("#94a3b8")
    layout.add_child(status_label)

    size = Vector2(680, 460)
    position = (host.size - size) * 0.5
    desktop_root.resized.connect(fit_window, CONNECT_DEFERRED)
    hide()


func make_button(text: String, tooltip: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.tooltip_text = tooltip
    button.custom_minimum_size = Vector2(38, 32)
    DesktopTheme.style_button(button)
    button.pressed.connect(callback)
    return button


func has_document() -> bool:
    return not document_path.is_empty()


func is_dirty() -> bool:
    return has_document() and editor.text != baseline


func update_title() -> void:
    title_label.text = ("* " if is_dirty() else "") + document_path.get_file() + " - Bloco de Notas"


func open_document(path: String) -> void:
    path = filesystem.normalize(path)
    if not filesystem.is_file(path) or filesystem.is_protected_file(path):
        return
    if has_document() and path == document_path:
        if not is_dirty() and pending_action.is_empty() and filesystem.read_file(path) != baseline:
            load_document(path)
        else:
            restore_window()
        return
    if not pending_action.is_empty():
        restore_window()
        return
    if is_dirty():
        ask_unsaved("open", path)
        return
    load_document(path)


func load_document(path: String) -> void:
    if not filesystem.is_file(path) or filesystem.is_protected_file(path):
        status_label.text = "O arquivo não está disponível."
        return
    document_path = path
    baseline = filesystem.read_file(path)
    editor.text = baseline
    editor.clear_undo_history()
    editor.set_caret_line(0)
    editor.set_caret_column(0)
    status_label.text = path
    update_title()
    restore_window()


func save_document() -> bool:
    if not has_document():
        return false
    if not filesystem.is_file(document_path) or filesystem.is_protected_file(document_path):
        status_label.text = "Arquivo removido, movido ou protegido. Texto mantido."
        return false
    if filesystem.read_file(document_path) != baseline:
        status_label.text = "Arquivo alterado externamente. Salvamento cancelado."
        return false
    if not filesystem.write_file(document_path, editor.text):
        status_label.text = "Não foi possível salvar."
        return false
    baseline = editor.text
    update_title()
    status_label.text = "Arquivo salvo."
    return true


func ask_unsaved(action: String, path: String = "") -> void:
    pending_action = action
    pending_path = path
    prompt_label.text = "Salvar as alterações de " + document_path.get_file() + "?"
    prompt.show()
    restore_window()


func resolve_pending(choice: String) -> void:
    if pending_action.is_empty():
        return
    if choice == "save" and not save_document():
        return
    var action := pending_action
    var path := pending_path
    pending_action = ""
    pending_path = ""
    prompt.hide()
    if choice == "cancel":
        editor.grab_focus()
        return
    if action == "open":
        load_document(path)
    else:
        close_document()


func request_close() -> void:
    if not pending_action.is_empty():
        resolve_pending("cancel")
        return
    if is_dirty():
        ask_unsaved("close")
        return
    close_document()


func close_document() -> void:
    dragging = false
    hide()
    pending_action = ""
    pending_path = ""
    prompt.hide()
    document_path = ""
    baseline = ""
    editor.text = ""
    editor.clear_undo_history()
    document_closed.emit()


func minimize_window() -> void:
    dragging = false
    hide()


func restore_window() -> void:
    if not has_document():
        return
    show()
    move_to_front()
    fit_window()
    editor.grab_focus()


func toggle_maximize() -> void:
    if maximized:
        maximized = false
        position = restore_rect.position
        size = restore_rect.size
    else:
        restore_rect = Rect2(position, size)
        maximized = true
    dragging = false
    fit_window()


func fit_window() -> void:
    if not is_instance_valid(desktop_root):
        return
    var origin := Vector2(12, 48)
    var available := (desktop_root.size - Vector2(24, 145)).max(Vector2.ZERO)
    var target := available if maximized else size.min(available)
    size = target.max(get_combined_minimum_size())
    position = origin if maximized else position.clamp(origin, (origin + available - size).max(origin))


func on_titlebar_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and event.double_click:
            toggle_maximize()
        else:
            dragging = event.pressed and not maximized
    elif event is InputEventMouseMotion and dragging:
        position += event.relative
        fit_window()
