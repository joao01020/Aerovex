extends VBoxContainer

signal text_file_requested(path: String)

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const FOLDER_ICON = preload(
    "res://assets/computer/icons/folder.svg"
)

const FILE_ICON = preload(
    "res://assets/computer/icons/document.svg"
)

var filesystem

var current_path: String = "/home/player"
var history: Array[String] = []
var history_index: int = -1

var clipboard_path: String = ""
var clipboard_move: bool = false

var address_input: LineEdit
var entries: ItemList
var status_label: Label

var back_button: Button
var forward_button: Button

var name_panel: HBoxContainer
var name_input: LineEdit
var name_action: String
var name_target: String

var editor_panel: VBoxContainer
var editor: TextEdit
var editor_title: Label
var editing_path: String

var delete_panel: HBoxContainer
var delete_label: Label
var delete_target: String


func initialize(fs) -> void:
    filesystem = fs

    size_flags_vertical = Control.SIZE_EXPAND_FILL
    size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var toolbar := HBoxContainer.new()
    add_child(toolbar)

    back_button = make_button("<", go_back)
    toolbar.add_child(back_button)

    forward_button = make_button(">", go_forward)
    toolbar.add_child(forward_button)

    toolbar.add_child(make_button("Subir", go_parent))

    address_input = LineEdit.new()
    address_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    address_input.text_submitted.connect(navigate)

    toolbar.add_child(address_input)

    toolbar.add_child(
        make_button("Atualizar", refresh)
    )

    var actions := HBoxContainer.new()
    add_child(actions)

    actions.add_child(
        make_button("+ Pasta", request_name.bind("directory"))
    )

    actions.add_child(
        make_button("+ Arquivo", request_name.bind("file"))
    )

    actions.add_child(
        make_button("Renomear", request_name.bind("rename"))
    )

    actions.add_child(
        make_button("Copiar", copy_selected.bind(false))
    )

    actions.add_child(
        make_button("Recortar", copy_selected.bind(true))
    )

    actions.add_child(
        make_button("Colar", paste_file)
    )

    actions.add_child(
        make_button("Excluir", request_delete)
    )

    add_child(HSeparator.new())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_child(body)

    var sidebar := VBoxContainer.new()
    sidebar.custom_minimum_size.x = 125

    body.add_child(sidebar)

    var locations := {
        "Inicio": "/home/player",
        "Desktop": "/home/player/Desktop",
        "Documents": "/home/player/Documents",
        "Downloads": "/home/player/Downloads",
        "Projects": "/home/player/Projects",
        "Sistema": "/"
    }

    var heading := Label.new()
    heading.text = "LOCAIS"
    heading.modulate = Color("#8294a6")

    sidebar.add_child(heading)

    for location in locations:
        var button := make_button(
            location,
            navigate.bind(locations[location])
        )

        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        sidebar.add_child(button)

    body.add_child(VSeparator.new())

    entries = ItemList.new()

    entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    entries.size_flags_vertical = Control.SIZE_EXPAND_FILL

    entries.max_columns = 0
    entries.fixed_column_width = 110
    entries.fixed_icon_size = Vector2i(48, 48)
    entries.icon_mode = ItemList.ICON_MODE_TOP
    entries.same_column_width = true
    entries.max_text_lines = 2

    entries.add_theme_constant_override("h_separation", 12)
    entries.add_theme_constant_override("v_separation", 12)

    entries.item_activated.connect(open_entry)

    body.add_child(entries)

    create_name_panel()
    create_editor()
    create_delete_panel()

    status_label = Label.new()
    status_label.modulate = Color("#8294a6")
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    add_child(status_label)

    filesystem.changed.connect(refresh)

    navigate(current_path)


func make_button(text: String, action: Callable) -> Button:
    var button := Button.new()

    button.text = text

    DesktopTheme.style_button(button)
    button.pressed.connect(action)

    return button


func navigate(path: String) -> void:
    path = filesystem.normalize(path, current_path)

    if not filesystem.is_directory(path):
        status_label.text = "Diretorio inexistente."
        return

    if history_index >= 0 and path == current_path:
        refresh()
        return

    history.resize(history_index + 1)
    history.append(path)

    history_index = history.size() - 1
    current_path = path

    refresh()


func go_back() -> void:
    if history_index <= 0:
        return

    history_index -= 1
    current_path = history[history_index]

    refresh()


func go_forward() -> void:
    if history_index >= history.size() - 1:
        return

    history_index += 1
    current_path = history[history_index]

    refresh()


func go_parent() -> void:
    if current_path != "/":
        navigate(current_path.get_base_dir())


func refresh() -> void:
    entries.clear()

    address_input.text = current_path

    back_button.disabled = history_index <= 0
    forward_button.disabled = history_index >= history.size() - 1

    var items: PackedStringArray = filesystem.list_directory(
        current_path
    )

    var folders: int = 0
    var files: int = 0

    for entry in items:
        if entry.ends_with("/"):
            add_entry(entry.trim_suffix("/"), true)
            folders += 1

    for entry in items:
        if not entry.ends_with("/"):
            add_entry(entry, false)
            files += 1

    status_label.text = (
        str(folders) + " pastas | "
        + str(files) + " arquivos | "
        + current_path
    )


func add_entry(filename: String, directory: bool) -> void:
    var index := entries.add_item(
        filename,
        FOLDER_ICON if directory else FILE_ICON
    )

    entries.set_item_metadata(
        index,
        current_path.path_join(filename)
    )


func selected_path() -> String:
    var selected := entries.get_selected_items()

    if selected.is_empty():
        return ""

    return str(entries.get_item_metadata(selected[0]))


func open_entry(index: int) -> void:
    var path: String = entries.get_item_metadata(index)

    if filesystem.is_directory(path):
        navigate(path)
    elif filesystem.is_file(path):
        open_editor(path)


func create_name_panel() -> void:
    name_panel = HBoxContainer.new()
    add_child(name_panel)

    name_input = LineEdit.new()
    name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    name_input.text_submitted.connect(
        func(_text: String): confirm_name()
    )

    name_panel.add_child(name_input)

    name_panel.add_child(
        make_button("Confirmar", confirm_name)
    )

    name_panel.add_child(
        make_button("Cancelar", name_panel.hide)
    )

    name_panel.hide()


func request_name(action: String) -> void:
    name_action = action
    name_target = current_path

    name_input.clear()
    name_input.placeholder_text = "Nome"

    if action == "rename":
        name_target = selected_path()

        if not filesystem.is_file(name_target) or name_target.is_empty():
            status_label.text = "Selecione um arquivo."
            return

        name_input.text = name_target.get_file()

    name_panel.show()
    name_input.grab_focus()
    name_input.select_all()


func valid_name(filename: String) -> bool:
    return (
        not filename.is_empty()
        and filename != "."
        and filename != ".."
        and not filename.contains("/")
        and not filename.contains("\\")
    )


func confirm_name() -> void:
    var filename := name_input.text.strip_edges()

    if not valid_name(filename):
        status_label.text = "Nome invalido."
        return

    var path := name_target.path_join(filename)
    var success: bool = false

    match name_action:
        "directory":
            success = filesystem.make_directory(path)

        "file":
            if not filesystem.exists(path):
                success = filesystem.write_file(path, "")

        "rename":
            success = filesystem.rename_file(
                name_target, filename
            )

    if success:
        name_panel.hide()
        status_label.text = "Operacao concluida."
    else:
        status_label.text = "Operacao recusada."


func copy_selected(move: bool) -> void:
    var path := selected_path()

    if path.is_empty() or not filesystem.is_file(path):
        status_label.text = "Selecione um arquivo."
        return

    clipboard_path = path
    clipboard_move = move

    status_label.text = (
        "Recortado: " if move else "Copiado: "
    ) + path.get_file()


func paste_file() -> void:
    if clipboard_path.is_empty():
        status_label.text = "Nenhum arquivo copiado."
        return

    var destination := current_path.path_join(
        clipboard_path.get_file()
    )

    var success: bool

    if clipboard_move:
        success = filesystem.move_file(
            clipboard_path, destination
        )
    else:
        success = filesystem.copy_file(
            clipboard_path, destination
        )

    if success:
        if clipboard_move:
            clipboard_path = ""
            clipboard_move = false

        status_label.text = "Arquivo transferido."
    else:
        status_label.text = "Destino invalido ou arquivo existente."


func create_editor() -> void:
    editor_panel = VBoxContainer.new()

    editor_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_child(editor_panel)

    editor_title = Label.new()
    editor_panel.add_child(editor_title)

    editor = TextEdit.new()

    editor.custom_minimum_size.y = 120
    editor.size_flags_vertical = Control.SIZE_EXPAND_FILL

    editor_panel.add_child(editor)

    var actions := HBoxContainer.new()
    editor_panel.add_child(actions)

    actions.add_child(
        make_button("Salvar", save_editor)
    )

    actions.add_child(
        make_button("Fechar sem salvar", editor_panel.hide)
    )

    editor_panel.hide()


func open_editor(path: String) -> void:
    if filesystem.is_protected_file(path):
        status_label.text = (
            "Arquivo criptografado. "
            + "Não é possível visualizar seu conteúdo."
        )
        return

    # Open every unprotected .txt in the independent desktop window.
    if path.get_extension().to_lower() == "txt" and not text_file_requested.get_connections().is_empty():
        text_file_requested.emit(path)
        return

    if editor_panel.visible:
        status_label.text = "Salve ou feche o editor atual."
        return

    editing_path = path
    editor_title.text = path.get_file()
    editor.text = filesystem.read_file(path)

    editor_panel.show()
    editor.grab_focus()


func save_editor() -> void:
    if not filesystem.is_file(editing_path):
        status_label.text = "O arquivo original nao existe."
        return

    if filesystem.write_file(editing_path, editor.text):
        status_label.text = "Arquivo salvo."
        editor_panel.hide()
    else:
        status_label.text = "Falha ao salvar."


func create_delete_panel() -> void:
    delete_panel = HBoxContainer.new()
    add_child(delete_panel)

    delete_label = Label.new()
    delete_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    delete_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

    delete_panel.add_child(delete_label)

    delete_panel.add_child(
        make_button("Excluir", confirm_delete)
    )

    delete_panel.add_child(
        make_button("Cancelar", delete_panel.hide)
    )

    delete_panel.hide()


func request_delete() -> void:
    var path := selected_path()

    if path.is_empty() or not filesystem.is_file(path):
        status_label.text = "Selecione um arquivo."
        return

    delete_target = path
    delete_label.text = "Excluir " + path.get_file() + "?"

    delete_panel.show()


func confirm_delete() -> void:
    if filesystem.remove_file(delete_target):
        status_label.text = "Arquivo excluido."
    else:
        status_label.text = "Falha ao excluir."

    delete_panel.hide()
