extends Control

signal drone_pressed

const SLOT_COUNT: int = 8
const HARDWARE_DEADZONE: float = 0.35
const OUTER_RADIUS: float = 140.0
const INNER_RADIUS: float = 65.0
const ACCENT := Color("#7fffd0")
const MUTED := Color("#94a3b8")

var has_drone: bool = false
var has_usb: bool = false
var has_esp32: bool = false
var drone_selected: bool = false
var integrity: float = 100.0
var tutorial_highlight: bool = false
var hovered_slot: int = -1
var pulse_time: float = 0.0


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    mouse_exited.connect(clear_hover)
    add_to_group("radial_inventory")


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return

    if tutorial_highlight:
        pulse_time += delta
        queue_redraw()


func update_equipment(
    available: bool,
    selected: bool,
    health: float
) -> void:
    has_drone = available
    drone_selected = selected
    integrity = clampf(health, 0.0, 100.0)

    queue_redraw()


func clear_hover() -> void:
    hovered_slot = -1
    queue_redraw()


func get_slot_at(point: Vector2) -> int:
    var offset := point - size / 2.0
    var distance := offset.length()

    if distance < INNER_RADIUS or distance > OUTER_RADIUS:
        return -1

    var angle := fposmod(
        offset.angle() + PI / 2.0 + TAU / SLOT_COUNT / 2.0,
        TAU
    )

    return int(angle / (TAU / SLOT_COUNT))


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        hovered_slot = get_slot_at(event.position)
        queue_redraw()

    elif event is InputEventMouseButton:
        if (
            event.pressed
            and event.button_index == MOUSE_BUTTON_LEFT
            and get_slot_at(event.position) == 0
            and has_drone
        ):
            drone_pressed.emit()
            accept_event()


func _draw() -> void:
    var center := size / 2.0

    draw_circle(
        center,
        INNER_RADIUS - 4.0,
        Color(0.035, 0.055, 0.075, 0.88)
    )

    for index in range(SLOT_COUNT):
        draw_slot(center, index)

    draw_center_information(center)

    draw_centered_text(
        "INVENTÁRIO",
        center + Vector2(0, -163),
        14,
        MUTED
    )

    draw_centered_text(
        "TAB / ESC — Fechar",
        center + Vector2(0, 169),
        12,
        MUTED
    )


func draw_slot(center: Vector2, index: int) -> void:
    var angle := -PI / 2.0 + index * TAU / SLOT_COUNT
    var half_angle := TAU / SLOT_COUNT / 2.0 - 0.025

    var points := PackedVector2Array()

    for segment in range(25):
        var a := lerpf(
            angle - half_angle,
            angle + half_angle,
            float(segment) / 24.0
        )

        points.append(
            center + Vector2.from_angle(a) * OUTER_RADIUS
        )

    for segment in range(24, -1, -1):
        var a := lerpf(
            angle - half_angle,
            angle + half_angle,
            float(segment) / 24.0
        )

        points.append(
            center + Vector2.from_angle(a) * INNER_RADIUS
        )

    var fill := Color(0.07, 0.10, 0.14, 0.82)
    var border := Color("#34414b")
    var border_width: float = 1.0

    if index == 0 and has_drone:
        fill = Color(0.12, 0.19, 0.20, 0.92)

        if drone_selected or hovered_slot == 0:
            fill = Color(0.12, 0.28, 0.23, 0.94)
            border = ACCENT
            border_width = 2.0

        elif tutorial_highlight:
            border = ACCENT
            border.a = 0.6 + sin(pulse_time * 4.0) * 0.4
            border_width = 2.0

    if index == 1 and has_usb:
        fill = Color(0.12, 0.19, 0.20, 0.92)

        if hovered_slot == 1:
            border = ACCENT
            border_width = 2.0

    if index == 2 and has_esp32:
        fill = Color(0.12, 0.19, 0.20, 0.92)

        if hovered_slot == 2:
            border = ACCENT
            border_width = 2.0

    if hovered_slot == index:
        fill = Color(0.12, 0.28, 0.23, 0.94)
        border = ACCENT
        border_width = 2.0

    draw_colored_polygon(points, fill)

    points.append(points[0])

    draw_polyline(
        points,
        border,
        border_width,
        true
    )

    var icon_position := (
        center
        + Vector2.from_angle(angle)
        * (INNER_RADIUS + OUTER_RADIUS) / 2.0
    )

    if index == 0 and has_drone:
        draw_drone_icon(icon_position)
    elif index == 1 and has_usb:
        draw_usb_icon(icon_position)
    elif index == 2 and has_esp32:
        draw_esp32_icon(icon_position)
    else:
        draw_circle(
            icon_position,
            2.0,
            Color("#48545e")
        )


func draw_drone_icon(center: Vector2) -> void:
    var color := ACCENT if drone_selected else Color("#b9cbd0")

    var motors: Array[Vector2] = [
        Vector2(-19, -13),
        Vector2(19, -13),
        Vector2(-19, 13),
        Vector2(19, 13)
    ]

    for motor in motors:
        draw_line(
            center,
            center + motor,
            color,
            3.0,
            true
        )

        draw_arc(
            center + motor,
            9.0,
            0.0,
            TAU,
            32,
            color,
            1.5,
            true
        )

        draw_circle(center + motor, 2.5, color)

    draw_rect(
        Rect2(center - Vector2(7, 11), Vector2(14, 22)),
        Color("#172b29")
    )

    draw_rect(
        Rect2(center - Vector2(7, 11), Vector2(14, 22)),
        color,
        false,
        1.5
    )


func draw_center_information(center: Vector2) -> void:
    if (
        hovered_slot >= 0
        and not (
            (hovered_slot == 0 and has_drone)
            or (hovered_slot == 1 and has_usb)
            or (hovered_slot == 2 and has_esp32)
        )
    ):
        draw_centered_text(
            "Vazio",
            center + Vector2(0, 5),
            18,
            MUTED
        )
        return


    if has_esp32 and (
        hovered_slot == 2
        or (
            hovered_slot == -1
            and not has_drone
            and not has_usb
        )
    ):
        draw_centered_text(
            "ESP32",
            center + Vector2(0, -10),
            18,
            Color.WHITE
        )

        draw_centered_text(
            "Equipamento",
            center + Vector2(0, 10),
            11,
            MUTED
        )

        draw_centered_text(
            "Armazenado",
            center + Vector2(0, 28),
            11,
            ACCENT
        )

        return

    if has_usb and (hovered_slot == 1 or not has_drone):
        draw_centered_text(
            "Pendrive",
            center + Vector2(0, -10),
            18,
            Color.WHITE
        )

        draw_centered_text(
            "Item de missão",
            center + Vector2(0, 10),
            11,
            MUTED
        )

        draw_centered_text(
            "Armazenado",
            center + Vector2(0, 28),
            11,
            ACCENT
        )

        return

    if not has_drone:
        draw_centered_text(
            "Vazio",
            center + Vector2(0, 5),
            18,
            MUTED
        )
        return

    draw_centered_text(
        "Drone",
        center + Vector2(0, -18),
        21,
        Color.WHITE
    )

    draw_centered_text(
        "Integridade %.0f%%" % integrity,
        center + Vector2(0, 3),
        11,
        MUTED
    )

    var bar_position := center + Vector2(-36, 13)

    draw_rect(
        Rect2(bar_position, Vector2(72, 4)),
        Color("#34434b")
    )

    draw_rect(
        Rect2(
            bar_position,
            Vector2(72 * integrity / 100.0, 4)
        ),
        ACCENT
    )

    var status := (
        "Selecionado" if drone_selected else "Armazenado"
    )

    draw_centered_text(
        status,
        center + Vector2(0, 35),
        11,
        ACCENT if drone_selected else MUTED
    )


func draw_centered_text(
    value: String,
    position: Vector2,
    font_size: int,
    color: Color
) -> void:
    var font := ThemeDB.fallback_font

    var width := font.get_string_size(
        value,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size
    ).x

    draw_string(
        font,
        position - Vector2(width / 2.0, 0),
        value,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size,
        color
    )


func update_mission_items(usb_available: bool) -> void:
    if has_usb == usb_available:
        return

    has_usb = usb_available
    queue_redraw()


func draw_usb_icon(center: Vector2) -> void:
    var color := ACCENT if hovered_slot == 1 else Color("#b9cbd0")

    draw_rect(
        Rect2(center + Vector2(-8, -8), Vector2(16, 26)),
        color
    )

    draw_rect(
        Rect2(center + Vector2(-5, -19), Vector2(10, 11)),
        Color("#aab4be")
    )

    for x in [-3.0, 1.0]:
        draw_rect(
            Rect2(center + Vector2(x, -16), Vector2(2, 3)),
            Color("#34414b")
        )


func update_hardware_selection(direction: Vector2) -> void:
    if not is_visible_in_tree():
        return

    if direction.length() < HARDWARE_DEADZONE:
        return

    var point := (
        size / 2.0
        + direction.normalized()
        * (INNER_RADIUS + OUTER_RADIUS) / 2.0
    )

    var slot := get_slot_at(point)

    if slot != hovered_slot:
        hovered_slot = slot
        queue_redraw()


func confirm_hardware_selection() -> void:
    if not is_visible_in_tree():
        return

    if hovered_slot == 0 and has_drone:
        drone_pressed.emit()


func update_esp32(available: bool) -> void:
    if has_esp32 == available:
        return

    has_esp32 = available
    queue_redraw()


func draw_esp32_icon(center: Vector2) -> void:
    var color := ACCENT if hovered_slot == 2 else Color("#b9cbd0")

    var board := Rect2(
        center + Vector2(-12, -23),
        Vector2(24, 46)
    )

    draw_rect(board, Color("#183c30"))
    draw_rect(board, color, false, 1.5)

    draw_rect(
        Rect2(center + Vector2(-8, -17), Vector2(16, 18)),
        Color("#b8c2c7")
    )

    draw_rect(
        Rect2(center + Vector2(-5, 5), Vector2(10, 9)),
        Color("#171b20")
    )

    draw_rect(
        Rect2(center + Vector2(-5, 17), Vector2(10, 8)),
        Color("#b8c2c7")
    )

    for side in [-1.0, 1.0]:
        for index in range(10):
            draw_rect(
                Rect2(
                    center + Vector2(
                        side * 10.0 - 1.0,
                        -19.0 + index * 4.0
                    ),
                    Vector2(2, 2)
                ),
                Color("#c5a45b")
            )
