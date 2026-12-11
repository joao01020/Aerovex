extends VBoxContainer

signal logout_requested

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var camera_highlights: Dictionary = {}
var guidance_label: Label
var recordings_heading: Label

var camera_buttons: Array[Button] = []
var selected_camera_label: Label
var camera_details: VBoxContainer

var selected_camera: String = ""
var recording_storage
var filesystem


func initialize(
    information: Dictionary,
    username: String,
    storage = null,
    virtual_filesystem = null
) -> void:
    recording_storage = storage
    filesystem = virtual_filesystem

    size_flags_horizontal = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 12)

    var header := HBoxContainer.new()
    add_child(header)

    var heading := make_label(
        str(information["title"]), 26
    )

    heading.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    header.add_child(heading)

    var logout := make_button(
        "Sair",
        request_logout
    )

    header.add_child(logout)

    var subtitle := make_label(
        str(information["name"])
        + " | Sistema de vigilância",
        13
    )

    subtitle.modulate = Color("#8294a6")
    add_child(subtitle)

    var status := make_label(
        "Servidor online | Sessão: " + username,
        13
    )

    status.modulate = Color("#79d5a4")
    add_child(status)

    add_child(HSeparator.new())

    var summary := PanelContainer.new()

    summary.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#192432"), 8
        )
    )

    add_child(summary)

    var summary_content := VBoxContainer.new()
    summary.add_child(summary_content)

    summary_content.add_child(
        make_label("DISPOSITIVOS CADASTRADOS", 12)
    )

    summary_content.add_child(
        make_label("06", 28)
    )

    guidance_label = make_label("", 14)
    guidance_label.modulate = Color("#7fffd0")
    guidance_label.hide()

    add_child(guidance_label)

    add_child(make_label("CÂMERAS", 13))

    var grid := GridContainer.new()
    grid.columns = 2

    grid.add_theme_constant_override(
        "h_separation", 8
    )

    grid.add_theme_constant_override(
        "v_separation", 8
    )

    add_child(grid)

    var group := ButtonGroup.new()

    for index in range(1, 7):
        var camera_id := "camera-%03d" % index

        var count := get_camera_recording_count(camera_id)

        var button_text := camera_id.to_upper()

        if count > 0:
            button_text += (
                "\nMovimento detectado"
                + "\n%d gravação(ões)" % count
            )
        else:
            button_text += "\n0 gravações"

        var button := make_button(
            button_text,
            select_camera.bind(camera_id)
        )

        if count > 0:
            button.add_theme_color_override(
                "font_color", Color("#fbbf24")
            )

        button.toggle_mode = true
        button.button_group = group

        button.custom_minimum_size.y = 78

        button.size_flags_horizontal = (
            Control.SIZE_EXPAND_FILL
        )

        button.tooltip_text = (
            "Consultar dispositivo"
        )

        camera_buttons.append(button)
        grid.add_child(button)

        var highlight := TutorialHighlight.new()
        highlight.attach_to(button)

        camera_highlights[camera_id] = highlight

    add_child(HSeparator.new())

    selected_camera_label = make_label("", 20)
    add_child(selected_camera_label)

    camera_details = VBoxContainer.new()

    camera_details.add_theme_constant_override(
        "separation", 10
    )

    add_child(camera_details)

    camera_buttons[0].set_pressed_no_signal(true)

    select_camera("camera-001")


func make_label(
    value: String,
    font_size: int = 14
) -> Label:
    var label := Label.new()

    label.text = value

    label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func make_button(
    value: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = value
    button.custom_minimum_size.y = 36

    DesktopTheme.style_button(button)

    button.pressed.connect(action)

    return button


func select_camera(camera_id: String) -> void:
    selected_camera = camera_id

    selected_camera_label.text = (
        camera_id.to_upper()
    )

    for child in camera_details.get_children():
        camera_details.remove_child(child)
        child.queue_free()

    var preview := PanelContainer.new()

    preview.custom_minimum_size.y = 120

    preview.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#090e15"), 6
        )
    )

    camera_details.add_child(preview)

    var unavailable := make_label(
        "Visualização indisponível", 13
    )

    unavailable.autowrap_mode = TextServer.AUTOWRAP_OFF

    unavailable.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    unavailable.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

    unavailable.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    unavailable.size_flags_vertical = Control.SIZE_EXPAND_FILL

    unavailable.modulate = Color("#8294a6")

    preview.add_child(unavailable)

    recordings_heading = make_label("GRAVAÇÕES", 13)
    camera_details.add_child(recordings_heading)

    render_recordings(camera_id)

    update_camera_guidance()

    if get_camera_recording_count(camera_id) > 0:
        scroll_to_recordings.call_deferred(camera_id)

    print("[CCTV] Camera selected: ", camera_id)


func request_logout() -> void:
    logout_requested.emit()


func render_recordings(camera_id: String) -> void:
    var recordings: Array[Dictionary] = []

    if recording_storage != null:
        recordings = recording_storage.get_recordings(
            camera_id
        )

    if recordings.is_empty():
        var empty := make_label(
            "Nenhuma gravação disponível."
        )

        empty.modulate = Color("#8294a6")
        camera_details.add_child(empty)
        return

    for recording in recordings:
        create_recording_card(recording)


func create_recording_card(recording: Dictionary) -> void:
    var card := PanelContainer.new()

    card.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#192432"), 8
        )
    )

    camera_details.add_child(card)

    var content := VBoxContainer.new()

    content.add_theme_constant_override(
        "separation", 8
    )

    card.add_child(content)

    var filename := make_label(
        str(recording["filename"]), 18
    )

    filename.modulate = Color("#8bbdf1")
    content.add_child(filename)

    var category := make_label(
        "Detecção de movimento", 13
    )

    category.modulate = Color("#fbbf24")
    content.add_child(category)

    var duration := make_label(
        "Duração: %d segundos" % int(recording["duration"]),
        13
    )

    duration.modulate = Color("#8294a6")
    content.add_child(duration)

    var actions := HBoxContainer.new()
    content.add_child(actions)

    var download := Button.new()
    download.text = "Baixar"
    var downloaded := has_downloaded_recording(recording)

    download.disabled = filesystem == null or downloaded

    if downloaded:
        download.text = "Baixado"

    download.pressed.connect(
        download_recording.bind(recording)
    )
    download.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    DesktopTheme.style_button(download)
    actions.add_child(download)

    var remove := Button.new()
    remove.text = "Excluir"
    remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    DesktopTheme.style_button(remove)

    remove.pressed.connect(
        confirm_recording_removal.bind(recording)
    )

    actions.add_child(remove)

    var highlight := TutorialHighlight.new()
    highlight.attach_to(remove)
    highlight.set_active(true)


func get_camera_recording_count(camera_id: String) -> int:
    if recording_storage == null:
        return 0

    return recording_storage.get_recordings(camera_id).size()


func update_camera_guidance() -> void:
    var has_recordings := false
    var selected_has_recordings := (
        get_camera_recording_count(selected_camera) > 0
    )

    for camera_id in camera_highlights:
        var count := get_camera_recording_count(
            str(camera_id)
        )

        if count > 0:
            has_recordings = true

        var highlight = camera_highlights[camera_id]

        highlight.set_active(
            count > 0 and not selected_has_recordings
        )

    guidance_label.visible = has_recordings

    if not has_recordings:
        return

    if selected_has_recordings:
        guidance_label.text = (
            "Gravação localizada. Exclua o arquivo de movimento."
        )
    else:
        guidance_label.text = (
            "Selecione a câmera que registrou "
            + "sua atividade."
        )


func scroll_to_recordings(camera_id: String) -> void:
    await get_tree().process_frame

    if selected_camera != camera_id:
        return

    if not is_instance_valid(recordings_heading):
        return

    var parent := get_parent()

    while parent != null:
        if parent is ScrollContainer:
            parent.ensure_control_visible(recordings_heading)
            return

        parent = parent.get_parent()


func confirm_recording_removal(recording: Dictionary) -> void:
    var dialog := ConfirmationDialog.new()

    dialog.title = "Excluir gravação"
    dialog.dialog_text = (
        "Deseja excluir permanentemente "
        + str(recording["filename"])
        + " do servidor?"
    )

    dialog.ok_button_text = "Excluir"
    dialog.cancel_button_text = "Cancelar"

    add_child(dialog)

    dialog.confirmed.connect(
        remove_recording.bind(recording)
    )

    dialog.confirmed.connect(dialog.queue_free)
    dialog.canceled.connect(dialog.queue_free)
    dialog.close_requested.connect(dialog.queue_free)

    dialog.popup_centered(Vector2i(420, 180))


func remove_recording(recording: Dictionary) -> void:
    if recording_storage == null:
        return

    var camera_id := str(recording["camera_id"])
    var recording_id := str(recording["id"])

    if not recording_storage.remove_recording(
        camera_id,
        recording_id
    ):
        return

    refresh_camera_buttons()
    select_camera(selected_camera)

    guidance_label.text = (
        "Gravação original removida do servidor."
    )

    guidance_label.show()

    print(
        "[CCTV] Recording removed: ",
        recording_id,
        " | Camera: ",
        camera_id
    )


func refresh_camera_buttons() -> void:
    for index in range(camera_buttons.size()):
        var camera_id := "camera-%03d" % (index + 1)
        var count := get_camera_recording_count(camera_id)
        var button := camera_buttons[index]

        button.text = camera_id.to_upper()

        if count > 0:
            button.text += (
                "\nMovimento detectado"
                + "\n%d gravação(ões)" % count
            )

            button.add_theme_color_override(
                "font_color", Color("#fbbf24")
            )
        else:
            button.text += "\n0 gravações"
            button.remove_theme_color_override("font_color")

    update_camera_guidance()


func get_download_path(recording: Dictionary) -> String:
    return "/home/player/Downloads/" + str(recording["filename"])


func has_downloaded_recording(recording: Dictionary) -> bool:
    if filesystem == null:
        return false

    var path := get_download_path(recording)

    if not filesystem.is_file(path):
        return false

    return filesystem.read_file(path) == JSON.stringify(recording)


func download_recording(recording: Dictionary) -> void:
    if filesystem == null or recording_storage == null:
        return

    var recording_id := str(recording["id"])
    var original: Dictionary = recording_storage.get_recording(
        recording_id
    )

    if original.is_empty():
        return

    if original != recording:
        return

    var path := get_download_path(original)

    if filesystem.exists(path):
        if not has_downloaded_recording(original):
            guidance_label.text = "Já existe outro arquivo com esse nome."
            guidance_label.show()
            return
    elif not filesystem.write_file(
        path,
        JSON.stringify(original)
    ):
        return

    select_camera(selected_camera)

    guidance_label.text = (
        "Gravação recuperada. Agora exclua "
        + "o arquivo original do servidor."
    )

    guidance_label.show()

    print("[CCTV] Recording downloaded: ", path)
