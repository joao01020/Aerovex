extends CanvasLayer

const ClockFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

@export var atmosphere: Node

var display: Label
var last_time := ""
var update_timer := 0.0


func _ready() -> void:
    if ClockFeatures.enabled("hide-world-clock"):
        hide()
        set_process(false)
        return

    layer = 5

    var panel := PanelContainer.new()
    add_child(panel)

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    panel.offset_left = -110.0
    panel.offset_right = -20.0
    panel.offset_top = 20.0
    panel.offset_bottom = 56.0
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.04, 0.06, 0.08, 0.72)
    style.set_corner_radius_all(5)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0

    panel.add_theme_stylebox_override("panel", style)

    display = Label.new()
    display.text = "--:--"
    display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    display.mouse_filter = Control.MOUSE_FILTER_IGNORE

    display.add_theme_font_size_override("font_size", 20)
    display.add_theme_color_override(
        "font_color", Color("#e2e9ed")
    )

    panel.add_child(display)
    update_clock()


func _process(delta: float) -> void:
    update_timer += delta

    if update_timer < 0.25:
        return

    update_timer = 0.0
    update_clock()


func update_clock() -> void:
    if not is_instance_valid(atmosphere):
        return

    var world_time := str(
        atmosphere.call("get_world_time")
    ).substr(0, 5)

    if world_time == last_time:
        return

    last_time = world_time
    display.text = world_time
