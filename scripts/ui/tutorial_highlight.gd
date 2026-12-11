extends Panel

var pulse_tween: Tween


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()
    style.bg_color = Color.TRANSPARENT
    style.border_color = Color("#7fffd0")
    style.set_border_width_all(2)
    style.set_corner_radius_all(6)

    add_theme_stylebox_override("panel", style)
    hide()


func set_active(enabled: bool) -> void:
    if visible == enabled:
        return

    if pulse_tween != null:
        if pulse_tween.is_valid():
            pulse_tween.kill()

    visible = enabled

    if not enabled:
        return

    modulate.a = 1.0

    pulse_tween = create_tween()
    pulse_tween.set_loops()
    pulse_tween.set_trans(Tween.TRANS_SINE)
    pulse_tween.set_ease(Tween.EASE_IN_OUT)

    pulse_tween.tween_property(
        self, "modulate:a", 0.35, 0.8
    )

    pulse_tween.tween_property(
        self, "modulate:a", 1.0, 0.8
    )


func attach_to(target: Control) -> void:
    target.add_child(self)

    set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    offset_left = 1
    offset_top = 1
    offset_right = -1
    offset_bottom = -1
