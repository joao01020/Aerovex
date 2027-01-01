extends CanvasLayer

var station: Node
var panel: PanelContainer
var title_label: Label
var status_label: Label
var progress_label: Label
var progress_bar: ProgressBar
var refresh_timer: Timer

var completion_elapsed := 0.0
var completion_shown := false


func _ready() -> void:
    layer = 9

    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    panel = PanelContainer.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    root.add_child(panel)

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    panel.offset_left = -260.0
    panel.offset_right = -16.0
    panel.offset_top = 100.0
    panel.offset_bottom = 180.0

    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.065, 0.095, 0.90)
    style.border_color = Color("#354956")
    style.set_border_width_all(1)
    style.set_corner_radius_all(8)

    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 10
    style.content_margin_bottom = 10

    panel.add_theme_stylebox_override(
        "panel", style
    )

    var layout := VBoxContainer.new()
    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE

    layout.add_theme_constant_override(
        "separation", 6
    )

    panel.add_child(layout)

    var header := HBoxContainer.new()
    header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_child(header)

    title_label = create_label(
        header, "Manutenção do drone", 13
    )

    title_label.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    progress_label = create_label(
        header, "0%", 12
    )

    progress_bar = ProgressBar.new()
    progress_bar.max_value = 100.0
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size.y = 5
    progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var background := StyleBoxFlat.new()
    background.bg_color = Color("#35424a")
    background.set_corner_radius_all(3)

    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("#72c9a7")
    fill.set_corner_radius_all(3)

    progress_bar.add_theme_stylebox_override(
        "background", background
    )

    progress_bar.add_theme_stylebox_override(
        "fill", fill
    )

    layout.add_child(progress_bar)

    status_label = create_label(layout, "", 12)
    status_label.modulate = Color("#aabac5")

    refresh_timer = Timer.new()
    refresh_timer.wait_time = 0.25
    refresh_timer.timeout.connect(refresh)

    add_child(refresh_timer)

    panel.hide()


func create_label(
    parent: Control,
    message: String,
    font_size: int
) -> Label:
    var label := Label.new()

    label.text = message
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    parent.add_child(label)

    return label


func track_repair(source: Node) -> void:
    station = source

    completion_elapsed = 0.0
    completion_shown = false

    title_label.text = "Manutenção do drone"
    title_label.modulate = Color.WHITE

    progress_bar.show()
    progress_label.show()

    panel.show()
    refresh_timer.start()

    refresh()


func refresh() -> void:
    if not is_instance_valid(station):
        stop_tracking()
        return

    var timer := station.get("repair_timer") as Timer

    if not is_instance_valid(timer):
        stop_tracking()
        return

    if not timer.is_stopped():
        var percentage := clampf(
            (1.0 - timer.time_left / timer.wait_time)
            * 100.0,
            0.0, 100.0
        )

        progress_bar.value = percentage

        progress_label.text = "%d%%" % int(
            percentage
        )

        var seconds := int(ceil(timer.time_left))
        var minutes := int(floor(float(seconds) / 60.0))

        status_label.text = (
            "Tempo restante: %dm %02ds"
            % [minutes, seconds % 60]
        )

        return

    if not bool(station.get("completed")):
        stop_tracking()
        return

    if not completion_shown:
        completion_shown = true

        title_label.text = "Manutenção concluída"
        title_label.modulate = Color("#72c9a7")

        progress_bar.value = 100.0
        progress_label.text = "100%"

        var integrity := float(
            station.call("get_integrity")
        )

        status_label.text = (
            "Drone disponível - Integridade %d%%"
            % int(integrity)
        )

    completion_elapsed += refresh_timer.wait_time

    if completion_elapsed >= 6.0:
        stop_tracking()


func stop_tracking() -> void:
    refresh_timer.stop()
    panel.hide()
