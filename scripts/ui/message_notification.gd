extends PanelContainer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const DISPLAY_DURATION: float = 12.0

var sender_label: Label
var body_label: Label
var animation: Tween


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#17212f"), 8)
    )

    var content := VBoxContainer.new()
    content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_theme_constant_override("separation", 8)

    add_child(content)

    var heading := Label.new()
    heading.text = "NOVA MENSAGEM"
    heading.modulate = Color("#8bbdf1")
    heading.add_theme_font_size_override("font_size", 13)
    content.add_child(heading)

    sender_label = Label.new()
    sender_label.add_theme_font_size_override("font_size", 18)
    content.add_child(sender_label)

    content.add_child(HSeparator.new())

    body_label = Label.new()
    body_label.custom_minimum_size.x = 300
    body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body_label.add_theme_font_size_override("font_size", 14)
    content.add_child(body_label)

    for child in content.get_children():
        child.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hide()


func display_message(message: Dictionary) -> void:
    if message.is_empty():
        return

    if animation != null and animation.is_valid():
        animation.kill()

    sender_label.text = str(message.get("sender", "Desconhecido"))
    body_label.text = str(message.get("body", ""))

    modulate.a = 0.0
    show()

    animation = create_tween()

    animation.tween_property(
        self, "modulate:a", 1.0, 0.25
    )

    animation.tween_interval(DISPLAY_DURATION)

    animation.tween_property(
        self, "modulate:a", 0.0, 0.35
    )

    animation.tween_callback(hide)
