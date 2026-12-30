extends CanvasLayer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const DISPLAY_DURATION: float = 4.0

var panel: PanelContainer
var heading: Label
var title_label: Label
var description: Label
var status_label: Label

var animation: Tween


func _ready() -> void:
    layer = 110

    create_interface()


func create_interface() -> void:
    var root := Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel = PanelContainer.new()
    root.add_child(panel)

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_RIGHT
    )

    panel.offset_left = -364
    panel.offset_right = -24
    panel.offset_top = -144
    panel.offset_bottom = -24

    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#17212f"), 8
        )
    )

    var content := VBoxContainer.new()

    content.add_theme_constant_override(
        "separation", 7
    )

    panel.add_child(content)

    heading = Label.new()
    heading.text = "DISPOSITIVO EXTERNO"

    heading.add_theme_font_size_override(
        "font_size", 12
    )

    content.add_child(heading)

    title_label = Label.new()

    title_label.add_theme_font_size_override(
        "font_size", 19
    )

    content.add_child(title_label)

    description = Label.new()

    description.add_theme_font_size_override(
        "font_size", 13
    )

    description.modulate = Color("#a6b6c8")
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    content.add_child(description)

    content.add_child(HSeparator.new())

    status_label = Label.new()

    status_label.add_theme_font_size_override(
        "font_size", 12
    )

    content.add_child(status_label)

    content.mouse_filter = Control.MOUSE_FILTER_IGNORE

    for child in content.get_children():
        child.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel.hide()


func display_connection(connected: bool) -> void:
    if animation != null and animation.is_valid():
        animation.kill()

    var accent := (
        Color("#79d5a4")
        if connected
        else Color("#ffb347")
    )

    heading.modulate = accent
    status_label.modulate = accent

    if connected:
        title_label.text = "Controle conectado"
        description.text = "ESP32-S3 • Pronto para uso"
        status_label.text = "Comunicação estabelecida"
    else:
        title_label.text = "Controle desconectado"
        description.text = "Conexão com o dispositivo perdida"
        status_label.text = "Teclado e mouse disponíveis"

    panel.modulate.a = 0.0

    panel.offset_left = -344
    panel.offset_right = -4

    panel.show()

    animation = create_tween()

    animation.set_parallel(true)

    animation.tween_property(
        panel, "modulate:a", 1.0, 0.25
    )

    animation.tween_property(
        panel, "offset_left", -364.0, 0.25
    ).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

    animation.tween_property(
        panel, "offset_right", -24.0, 0.25
    ).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

    animation.chain().tween_interval(
        DISPLAY_DURATION
    )

    animation.chain().tween_property(
        panel, "modulate:a", 0.0, 0.35
    )

    animation.chain().tween_callback(
        panel.hide
    )
