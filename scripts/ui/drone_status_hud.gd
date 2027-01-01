extends Control

const GREEN := Color("#72c9a7")
const YELLOW := Color("#dfb45e")
const RED := Color("#e36b61")
const INACTIVE := Color("#35424a")
const TEXT_COLOR := Color("#d5dce4")

var warning_label := Label.new()

var camera_label := Label.new()
var battery_label := Label.new()

var background := StyleBoxFlat.new()
var battery_outline := StyleBoxFlat.new()
var battery_fill := StyleBoxFlat.new()
var battery_terminal := StyleBoxFlat.new()

var active_bar := StyleBoxFlat.new()
var inactive_bar := StyleBoxFlat.new()

var signal_bars: int = 4
var battery_percent: int = 100


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    offset_left = -166.0
    offset_right = -12.0
    offset_top = 12.0
    offset_bottom = 36.0

    background.bg_color = Color(
        0.035, 0.065, 0.095, 0.82
    )
    background.set_corner_radius_all(8)

    battery_outline.bg_color = Color.TRANSPARENT
    battery_outline.border_color = Color("#8ca6a5")
    battery_outline.set_border_width_all(1)
    battery_outline.set_corner_radius_all(3)

    battery_fill.bg_color = GREEN
    battery_fill.set_corner_radius_all(1)

    battery_terminal.bg_color = Color("#8ca6a5")
    battery_terminal.set_corner_radius_all(1)

    active_bar.bg_color = GREEN
    active_bar.set_corner_radius_all(1)

    inactive_bar.bg_color = INACTIVE
    inactive_bar.set_corner_radius_all(1)

    configure_label(camera_label)
    camera_label.position = Vector2(8, 0)
    camera_label.size = Vector2(65, 24)
    add_child(camera_label)

    configure_label(battery_label)
    battery_label.position = Vector2(118, 0)
    battery_label.size = Vector2(28, 24)
    battery_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_RIGHT
    )
    add_child(battery_label)

    configure_label(warning_label)

    warning_label.position = Vector2(-100, 26)
    warning_label.size = Vector2(254, 22)

    warning_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_RIGHT
    )

    add_child(warning_label)
    warning_label.hide()

    update_status("TPS", 4, 100.0)


func configure_label(label: Label) -> void:
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_font_size_override(
        "font_size", 10
    )

    label.add_theme_color_override(
        "font_color", TEXT_COLOR
    )

    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func update_status(
    camera_type: String,
    bars: int,
    percentage: float
) -> void:
    var new_percent := clampi(
        int(ceil(percentage)), 0, 100
    )

    var camera_text := "DRONE | " + camera_type
    var new_bars := clampi(bars, 0, 4)

    if (
        camera_label.text == camera_text
        and signal_bars == new_bars
        and battery_percent == new_percent
    ):
        return

    camera_label.text = camera_text
    signal_bars = new_bars
    battery_percent = new_percent

    battery_label.text = "%d%%" % battery_percent

    queue_redraw()


func _draw() -> void:
    draw_style_box(
        background,
        Rect2(Vector2.ZERO, size)
    )

    var signal_color := GREEN

    if signal_bars == 0:
        signal_color = RED
    elif signal_bars <= 2:
        signal_color = YELLOW

    active_bar.bg_color = signal_color

    for index in range(4):
        var bar_height := 3.0 + index * 2.5

        draw_style_box(
            active_bar if index < signal_bars else inactive_bar,
            Rect2(
                77.0 + index * 3.8,
                17.0 - bar_height,
                2.4,
                bar_height
            )
        )

    var battery_color := GREEN

    if battery_percent <= 15:
        battery_color = RED
    elif battery_percent <= 30:
        battery_color = YELLOW

    draw_style_box(
        battery_outline,
        Rect2(98.0, 8.0, 16.0, 8.0)
    )

    draw_style_box(
        battery_terminal,
        Rect2(114.5, 10.0, 1.5, 4.0)
    )

    if battery_percent > 0:
        battery_fill.bg_color = battery_color

        draw_style_box(
            battery_fill,
            Rect2(
                100.0,
                10.0,
                12.0 * battery_percent / 100.0,
                4.0
            )
        )


func set_battery_warning(message: String) -> void:
    if warning_label.text == message:
        return

    warning_label.text = message
    warning_label.visible = not message.is_empty()

    warning_label.add_theme_color_override(
        "font_color",
        RED if battery_percent <= 15 else YELLOW
    )
