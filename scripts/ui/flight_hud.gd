extends CanvasLayer

@export var telemetry: Node

const ACCENT := Color("#7fffd0")
const BACKGROUND := Color(0.025, 0.06, 0.09, 0.85)

var speed_label: Label
var altitude_label: Label
var heading_label: Label
var status_label: Label
var fps_label: Label
var attitude_label: Label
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

	var header := create_panel(
		root, 0.0, 0.0, 1.0, 0.0,
		0, 0, 0, 60
	)

	create_label(
		header,
		"AEROVEX  /  FLIGHT SYSTEM",
		Vector2(20, 16),
		22
	)

	var left := create_panel(
		root, 0.0, 0.0, 0.0, 0.0,
		20, 85, 220, 205
	)

	create_label(left, "VELOCIDADE", Vector2(15, 10), 14)

	speed_label = create_label(
		left, "0.0", Vector2(15, 30), 36
	)

	create_label(left, "KM/H", Vector2(15, 85), 14)

	var right := create_panel(
		root, 1.0, 0.0, 1.0, 0.0,
		-220, 85, -20, 205
	)

	create_label(right, "ALTITUDE", Vector2(15, 10), 14)

	altitude_label = create_label(
		right, "0.0", Vector2(15, 30), 36
	)

	create_label(right, "METROS", Vector2(15, 85), 14)

	var compass := create_panel(
		root, 0.5, 0.0, 0.5, 0.0,
		-100, 75, 100, 120
	)

	heading_label = create_label(
		compass, "N  000°", Vector2(25, 8), 22
	)

	var footer := create_panel(
		root, 0.0, 1.0, 1.0, 1.0,
		0, -75, 0, 0
	)

	status_label = create_label(
		footer, "MODE: ASSISTED",
		Vector2(20, 8), 16
	)

	attitude_label = create_label(
		footer, "", Vector2(20, 38), 14
	)

	fps_label = create_label(
		footer, "", Vector2(0, 8), 16
	)

	fps_label.anchor_left = 1.0
	fps_label.anchor_right = 1.0
	fps_label.offset_left = -140
	fps_label.offset_right = -10

	gimbal_label = create_label(
		root, "", Vector2(20, 220), 16
	)

	var damage_panel := create_panel(
		root, 1.0, 0.0, 1.0, 0.0,
		-300, 225, -20, 345
	)

	damage_label = create_label(
		damage_panel,
		"INTEGRITY: 100%",
		Vector2(12, 12),
		20
	)

	motors_label = create_label(
		damage_panel,
		"",
		Vector2(12, 48),
		15
	)

	var crosshair := create_label(
		root, "+", Vector2.ZERO, 28
	)

	crosshair.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER
	)

	crosshair.offset_left = -10
	crosshair.offset_top = -18

func _process(_delta: float) -> void:
	if not is_instance_valid(telemetry):
		return

	update_damage_hud()

	speed_label.text = "%.1f" % telemetry.speed_kmh
	altitude_label.text = "%.1f" % telemetry.altitude

	heading_label.text = "%s  %03d°" % [
		telemetry.get_cardinal_direction(),
		int(telemetry.heading)
	]

	status_label.text = (
		"%s  |  MODE: %s  |  VERTICAL: %+.1f M/S"
		% [
			telemetry.drone.call("get_aircraft_status"),
			telemetry.get_flight_mode(),
			telemetry.vertical_speed
		]
	)

	attitude_label.text = (
		"PITCH: %+.1f°  |  ROLL: %+.1f°  |  TIME: %.0fs"
		% [
			telemetry.pitch,
			telemetry.roll,
			telemetry.flight_time
		]
	)

	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	var camera := get_viewport().get_camera_3d()

	if is_instance_valid(camera) and camera.has_method("get_gimbal_angle"):
		gimbal_label.text = "FPV | GIMBAL: %+.1f° | %s" % [
			camera.call("get_gimbal_angle"),
			camera.call("get_gimbal_mode")
		]
	else:
		gimbal_label.text = "CAMERA: TPS"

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

	panel.add_theme_stylebox_override("panel", style)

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

	label.add_theme_color_override("font_color", ACCENT)
	label.add_theme_font_size_override("font_size", font_size)

	return label


func update_damage_hud() -> void:
	var aircraft = telemetry.drone

	if not is_instance_valid(aircraft):
		return

	if not aircraft.has_method("get_integrity"):
		return

	var integrity: float = aircraft.get_integrity()
	var motors: Array = aircraft.get_motor_health()

	damage_label.text = "INTEGRITY: %.0f%%" % integrity

	var color := ACCENT

	if integrity <= 25.0:
		color = Color("#ff4040")
	elif integrity <= 70.0:
		color = Color("#ffb347")

	damage_label.add_theme_color_override(
		"font_color",
		color
	)

	motors_label.text = (
		"M1: %.0f%%   M2: %.0f%%\n"
		+ "M3: %.0f%%   M4: %.0f%%\n%s"
	) % [
		motors[0], motors[1],
		motors[2], motors[3],
		aircraft.get_damage_status()
	]
