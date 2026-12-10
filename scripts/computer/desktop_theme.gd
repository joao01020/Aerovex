extends RefCounted

const PANEL := Color("#17212f")
const BORDER := Color("#354453")
const HOVER := Color("#293d50")
const ACCENT := Color("#8bbdf1")


static func panel_style(
    color: Color = PANEL,
    radius: int = 10
) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()

    style.bg_color = color
    style.border_color = BORDER

    style.set_border_width_all(1)
    style.set_corner_radius_all(radius)

    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 8
    style.content_margin_bottom = 8

    return style


static func style_button(button: Button) -> void:
    button.focus_mode = Control.FOCUS_NONE

    button.add_theme_stylebox_override(
        "normal",
        panel_style(Color(0, 0, 0, 0))
    )

    button.add_theme_stylebox_override(
        "hover",
        panel_style(HOVER)
    )

    button.add_theme_stylebox_override(
        "pressed",
        panel_style(Color("#36566e"))
    )
