extends CanvasLayer

const WARNING_COLOR := Color("#fbbf24")
const DANGER_COLOR := Color("#ef4444")

@onready var generator = $"../SurveillanceGenerator"
@onready var controls = $"../ControlManager"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"

var root: Control
var panel: Panel
var status_label: Label
var percentage_label: Label
var description_label: Label
var exposure_bar: ProgressBar
var fill_style: StyleBoxFlat

var detection_elapsed: float = 0.0


func _ready() -> void:
    layer = 3

    create_interface()

    panel.hide()


func create_interface() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    panel = Panel.new()
    root.add_child(panel)

    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0

    panel.offset_left = -160
    panel.offset_right = 160
    panel.offset_top = -265
    panel.offset_bottom = -171

    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()

    style.bg_color = Color(0.04, 0.07, 0.1, 0.92)
    style.border_color = Color("#475569")
    style.set_border_width_all(1)
    style.set_corner_radius_all(5)

    panel.add_theme_stylebox_override("panel", style)

    status_label = Label.new()
    panel.add_child(status_label)

    status_label.position = Vector2(12, 8)
    status_label.add_theme_font_size_override(
        "font_size", 14
    )

    status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    percentage_label = Label.new()
    panel.add_child(percentage_label)

    percentage_label.position = Vector2(252, 8)
    percentage_label.size = Vector2(56, 22)

    percentage_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_RIGHT
    )

    percentage_label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    exposure_bar = ProgressBar.new()
    panel.add_child(exposure_bar)

    exposure_bar.position = Vector2(12, 34)
    exposure_bar.size = Vector2(296, 8)

    exposure_bar.min_value = 0.0
    exposure_bar.max_value = 100.0
    exposure_bar.show_percentage = false

    exposure_bar.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    var background_style := StyleBoxFlat.new()
    background_style.bg_color = Color("#334155")
    background_style.set_corner_radius_all(3)

    fill_style = StyleBoxFlat.new()
    fill_style.bg_color = WARNING_COLOR
    fill_style.set_corner_radius_all(3)

    exposure_bar.add_theme_stylebox_override(
        "background", background_style
    )

    exposure_bar.add_theme_stylebox_override(
        "fill", fill_style
    )

    description_label = Label.new()
    panel.add_child(description_label)

    description_label.position = Vector2(12, 66)

    description_label.add_theme_font_size_override(
        "font_size", 12
    )

    description_label.add_theme_color_override(
        "font_color", Color("#cbd5e1")
    )

    description_label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )


func _process(_delta: float) -> void:
    if desktop.desktop_open or inventory.inventory_open:
        panel.hide()
        return

    if not is_instance_valid(generator):
        panel.hide()
        return

    var service = generator.get_surveillance()

    if not is_instance_valid(service):
        panel.hide()
        return

    if not service.is_enabled():
        panel.hide()
        return

    var ratio: float = service.get_max_exposure_ratio()
    var detected: bool = service.is_target_detected()

    if detected:
        detection_elapsed += _delta

        if detection_elapsed >= 3.0:
            panel.hide()
            return
    else:
        detection_elapsed = 0.0

    if ratio <= 0.0 and not detected:
        panel.hide()
        return

    panel.show()

    var color := WARNING_COLOR

    if detected:
        color = DANGER_COLOR
        ratio = 1.0

        status_label.text = (
            "JOGADOR IDENTIFICADO"
            if service.is_player_detected()
            else "DRONE IDENTIFICADO"
        )
        description_label.text = "Detecção confirmada."
    else:
        status_label.text = "SENDO DETECTADO"
        description_label.text = "Saia do campo de visão."

    status_label.add_theme_color_override(
        "font_color", color
    )

    percentage_label.add_theme_color_override(
        "font_color", color
    )

    percentage_label.text = "%d%%" % roundi(
        ratio * 100.0
    )

    fill_style.bg_color = color
    exposure_bar.value = ratio * 100.0
