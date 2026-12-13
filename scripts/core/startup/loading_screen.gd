extends CanvasLayer

var status_label: Label
var progress_bar: ProgressBar


func _ready() -> void:
    layer = 1000
    process_mode = Node.PROCESS_MODE_ALWAYS

    var background := ColorRect.new()
    background.color = Color("#101416")
    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    add_child(background)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    background.add_child(center)

    var content := VBoxContainer.new()
    content.custom_minimum_size.x = 320.0
    content.add_theme_constant_override("separation", 18)
    center.add_child(content)

    var title := Label.new()
    title.text = "CARREGANDO"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 26)
    content.add_child(title)

    status_label = Label.new()
    status_label.text = "Preparando o mundo..."
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    content.add_child(status_label)

    progress_bar = ProgressBar.new()
    progress_bar.max_value = 100.0
    progress_bar.custom_minimum_size.y = 8.0
    progress_bar.show_percentage = false
    content.add_child(progress_bar)


func update_progress(value: float, message: String) -> void:
    progress_bar.value = clampf(value, 0.0, 100.0)
    status_label.text = message
