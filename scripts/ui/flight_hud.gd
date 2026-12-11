extends CanvasLayer

@export var telemetry: Node

const ACCENT := Color("#7fffd0")
const BACKGROUND := Color(0.025, 0.06, 0.09, 0.85)

const STATUS_IDLE := Color("#94a3b8")
const STATUS_ARMED := Color("#ffb347")
const STATUS_FLYING := Color("#7fffd0")
const STATUS_DESTROYED := Color("#ff4040")

var speed_label: Label
var altitude_label: Label
var heading_label: Label
var vertical_label: Label

var status_label: Label
var recovery_label: Label
var mode_label: Label

var pitch_label: Label
var roll_label: Label
var flight_time_label: Label

var fps_label: Label
var damage_label: Label
var motors_label: Label
var gimbal_label: Label


func _ready() -> void:
    var root := Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    create_header(root)

    recovery_label = create_label(
        root, "", Vector2.ZERO, 16
    )

    recovery_label.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    recovery_label.offset_left = -230
    recovery_label.offset_right = 230
    recovery_label.offset_top = 40
    recovery_label.offset_bottom = 85

    recovery_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    recovery_label.add_theme_color_override(
        "font_color", STATUS_ARMED
    )

    recovery_label.hide()
    create_speed_panel(root)
    create_altitude_panel(root)
    create_compass(root)
    create_damage_panel(root)
    create_telemetry_panel(root)

    gimbal_label = create_label(
        root, "", Vector2(20, 250), 16
    )

    fps_label = create_label(
        root, "", Vector2.ZERO, 16
    )

    fps_label.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_RIGHT
    )

    fps_label.offset_left = -140
    fps_label.offset_top = -42
    fps_label.offset_right = -24
    fps_label.offset_bottom = -20

    fps_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_RIGHT
    )

    var crosshair := create_label(
        root, "+", Vector2.ZERO, 28
    )

    crosshair.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    crosshair.offset_left = -10
    crosshair.offset_top = -18


func create_header(root: Control) -> void:
    var header := create_panel(
        root, 0.0, 0.0, 1.0, 0.0,
        0, 0, 0, 60
    )

    status_label = create_label(
        header,
        "DESARMADO",
        Vector2.ZERO,
        18
    )

    status_label.anchor_left = 1.0
    status_label.anchor_right = 1.0
    status_label.offset_left = -380
    status_label.offset_right = -185
    status_label.offset_top = 18

    status_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_RIGHT
    )

    var mode_panel := create_panel(
        header, 1.0, 0.0, 1.0, 0.0,
        -165, 12, -20, 48
    )

    mode_label = create_label(
        mode_panel,
        "NORMAL",
        Vector2.ZERO,
        18
    )

    mode_label.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    mode_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    mode_label.vertical_alignment = (
        VERTICAL_ALIGNMENT_CENTER
    )


func create_speed_panel(root: Control) -> void:
    var panel := create_panel(
        root, 0.0, 0.0, 0.0, 0.0,
        20, 85, 220, 235
    )

    create_label(
        panel, "VELOCIDADE", Vector2(15, 10), 14
    )

    speed_label = create_label(
        panel, "0.0", Vector2(15, 30), 36
    )

    create_label(
        panel, "KM/H", Vector2(15, 85), 14
    )

    vertical_label = create_label(
        panel,
        "VERTICAL: 0.0 m/s",
        Vector2(15, 115),
        14
    )


func create_altitude_panel(root: Control) -> void:
    var panel := create_panel(
        root, 1.0, 0.0, 1.0, 0.0,
        -220, 85, -20, 205
    )

    create_label(
        panel, "ALTITUDE", Vector2(15, 10), 14
    )

    altitude_label = create_label(
        panel, "0.0", Vector2(15, 30), 36
    )

    create_label(
        panel, "METROS", Vector2(15, 85), 14
    )


func create_compass(root: Control) -> void:
    var panel := create_panel(
        root, 0.5, 0.0, 0.5, 0.0,
        -100, 75, 100, 120
    )

    heading_label = create_label(
        panel, "N  000°", Vector2.ZERO, 22
    )

    heading_label.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    heading_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    heading_label.vertical_alignment = (
        VERTICAL_ALIGNMENT_CENTER
    )


func create_damage_panel(root: Control) -> void:
    var panel := create_panel(
        root, 1.0, 0.0, 1.0, 0.0,
        -300, 225, -20, 345
    )

    damage_label = create_label(
        panel,
        "INTEGRIDADE: 100%",
        Vector2(12, 12),
        20
    )

    motors_label = create_label(
        panel, "", Vector2(12, 48), 15
    )


func create_telemetry_panel(root: Control) -> void:
    var panel := create_panel(
        root, 1.0, 1.0, 1.0, 1.0,
        -300, -180, -20, -65
    )

    create_label(
        panel,
        "TELEMETRIA",
        Vector2(15, 10),
        14
    )

    pitch_label = create_label(
        panel,
        "PITCH: 0.0°",
        Vector2(15, 40),
        15
    )

    roll_label = create_label(
        panel,
        "ROLL: 0.0°",
        Vector2(145, 40),
        15
    )

    flight_time_label = create_label(
        panel,
        "TEMPO DE VOO: 0s",
        Vector2(15, 75),
        15
    )


func _process(_delta: float) -> void:
    if not is_instance_valid(telemetry):
        return

    fps_label.text = (
        "FPS: %d" % Engine.get_frames_per_second()
    )

    speed_label.text = "%.1f" % telemetry.speed_kmh
    altitude_label.text = "%.1f" % telemetry.altitude

    vertical_label.text = (
        "VERTICAL: %+.1f m/s"
        % telemetry.vertical_speed
    )

    heading_label.text = "%s  %03d°" % [
        telemetry.get_cardinal_direction(),
        int(telemetry.heading)
    ]

    pitch_label.text = (
        "PITCH: %+.1f°" % telemetry.pitch
    )

    roll_label.text = (
        "ROLL: %+.1f°" % telemetry.roll
    )

    flight_time_label.text = (
        "TEMPO DE VOO: %.0fs"
        % telemetry.flight_time
    )

    update_flight_status()
    update_recovery_hud()
    update_damage_hud()
    update_camera_hud()


func update_flight_status() -> void:
    var aircraft = telemetry.drone

    if not is_instance_valid(aircraft):
        return

    var status := str(
        aircraft.call("get_aircraft_status")
    ).to_upper()

    var status_color := ACCENT

    match status:
        "DISARMED":
            status_label.text = "DESARMADO"
            status_color = STATUS_IDLE

        "ARMED":
            status_label.text = "ARMADO"
            status_color = STATUS_ARMED

        "FLYING":
            status_label.text = "VOANDO"
            status_color = STATUS_FLYING

        "DESTROYED":
            status_label.text = "DESTRUÍDO"
            status_color = STATUS_DESTROYED

        _:
            status_label.text = status

    status_label.add_theme_color_override(
        "font_color", status_color
    )

    var mode := str(
        telemetry.get_flight_mode()
    ).to_upper()

    match mode:
        "NORMAL":
            mode_label.text = "NORMAL"

            mode_label.add_theme_color_override(
                "font_color", ACCENT
            )

        "SPORT":
            mode_label.text = "ESPORTIVO"

            mode_label.add_theme_color_override(
                "font_color", STATUS_ARMED
            )

        _:
            mode_label.text = mode

            mode_label.add_theme_color_override(
                "font_color", ACCENT
            )


func update_camera_hud() -> void:
    var camera := get_viewport().get_camera_3d()

    if (
        is_instance_valid(camera)
        and camera.has_method("get_gimbal_angle")
    ):
        var mode := str(
            camera.call("get_gimbal_mode")
        ).to_upper()

        if mode == "STABILIZED":
            mode = "ESTABILIZADO"
        elif mode == "MANUAL":
            mode = "MANUAL"

        gimbal_label.text = (
            "FPV | GIMBAL: %+.1f° | %s"
            % [
                camera.call("get_gimbal_angle"),
                mode
            ]
        )
    else:
        gimbal_label.text = "CÂMERA: TPS"


func update_damage_hud() -> void:
    var aircraft = telemetry.drone

    if not is_instance_valid(aircraft):
        return

    if not aircraft.has_method("get_integrity"):
        return

    var integrity: float = aircraft.get_integrity()
    var motors: Array = aircraft.get_motor_health()

    damage_label.text = (
        "INTEGRIDADE: %.0f%%" % integrity
    )

    var color := ACCENT

    if integrity <= 25.0:
        color = STATUS_DESTROYED
    elif integrity <= 70.0:
        color = STATUS_ARMED

    damage_label.add_theme_color_override(
        "font_color", color
    )

    var damage_status := str(
        aircraft.get_damage_status()
    ).to_upper()

    match damage_status:
        "OPERATIONAL":
            damage_status = "OPERACIONAL"
        "DAMAGED":
            damage_status = "DANIFICADO"
        "CRITICAL":
            damage_status = "CRÍTICO"
        "DESTROYED":
            damage_status = "DESTRUÍDO"

    motors_label.text = (
        "M1: %.0f%%   M2: %.0f%%\n"
        + "M3: %.0f%%   M4: %.0f%%\n%s"
    ) % [
        motors[0], motors[1],
        motors[2], motors[3],
        damage_status
    ]


func create_panel(
    parent: Control,
    left: float,
    top: float,
    right: float,
    bottom: float,
    offset_l: float,
    offset_t: float,
    offset_r: float,
    offset_b: float
) -> Panel:
    var panel := Panel.new()
    parent.add_child(panel)

    panel.anchor_left = left
    panel.anchor_top = top
    panel.anchor_right = right
    panel.anchor_bottom = bottom

    panel.offset_left = offset_l
    panel.offset_top = offset_t
    panel.offset_right = offset_r
    panel.offset_bottom = offset_b

    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()

    style.bg_color = BACKGROUND
    style.border_color = Color(0.5, 1.0, 0.8, 0.25)
    style.set_border_width_all(1)

    panel.add_theme_stylebox_override(
        "panel", style
    )

    return panel


func create_label(
    parent: Control,
    content: String,
    pos: Vector2,
    font_size: int
) -> Label:
    var label := Label.new()

    parent.add_child(label)

    label.text = content
    label.position = pos

    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_color_override(
        "font_color", ACCENT
    )

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func update_recovery_hud() -> void:
    var aircraft = telemetry.drone

    if not is_instance_valid(aircraft):
        recovery_label.hide()
        return

    if not aircraft.is_tipped_over():
        recovery_label.hide()
        return

    recovery_label.show()

    status_label.text = "TOMBADO"

    status_label.add_theme_color_override(
        "font_color", STATUS_ARMED
    )

    if aircraft.recovery_blocked:
        recovery_label.text = (
            "Reposicionamento bloqueado por obstáculo."
        )
    elif aircraft.can_recover_upright():
        recovery_label.text = (
            "Drone tombado. Pressione U para reposicionar."
        )
    else:
        recovery_label.text = (
            "Drone tombado. Aguarde a estabilização."
        )
