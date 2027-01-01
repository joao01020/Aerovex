extends RigidBody3D

const AircraftState = preload(
	"res://scripts/aircraft/aircraft_state.gd"
)

var aircraft_state := AircraftState.new()
var grounded: bool = false

var stored: bool = false
var saved_collision_layer: int = 1
var saved_collision_mask: int = 1


enum FlightMode {
	NORMAL,
	SPORT
}

@export var flight_mode: FlightMode = FlightMode.NORMAL

@export var normal_speed: float = 22.2222
@export var sport_speed: float = 41.6667

@export var normal_acceleration: float = 4.0
@export var sport_acceleration: float = 8.0

@export var normal_tilt: float = 28.0
@export var sport_tilt: float = 45.0

@export var climb_speed: float = 10.0
@export var descent_speed: float = 8.0

@export var min_altitude: float = -20.0
@export var max_altitude: float = 150.0

@export var altitude_gain: float = 2.0
@export var vertical_gain: float = 5.0
@export var velocity_gain: float = 1.8

@export_group("Damaged Flight")
@export var damage_sink_speed: float = 2.5
@export var damage_drift_acceleration: float = 2.0
@export var damage_oscillation_torque: float = 1.2
@export var damage_yaw_torque: float = 0.65
@export var damage_control_loss: float = 0.45

@export_group("")

var damage_flight_phase: float = 0.0

@export var stabilization: float = 32.0
@export var angular_damping: float = 8.0
@export var yaw_speed: float = 3.2
@export var yaw_gain: float = 12.0

@export var normal_motor_response: float = 6.0
@export var sport_motor_response: float = 9.0

@export var normal_braking: float = 9.0
@export var sport_braking: float = 12.0

@export var aerodynamic_drag: float = 0.04

@export var normal_turn_assist: float = 12.0
@export var sport_turn_assist: float = 15.0


# assisted_flight_v2
@export var sport_climb_speed: float = 18.0

# vertical_flight_v4
@export var sport_descent_speed: float = 15.0

@export var normal_vertical_acceleration: float = 8.0
@export var sport_vertical_acceleration: float = 14.0

@export var normal_vertical_braking: float = 12.0
@export var sport_vertical_braking: float = 10.0

var vertical_command_active: bool = false
var desired_vertical_velocity: float = 0.0



# gesture_maneuvers_v1
const FlightManeuvers = preload("res://scripts/flight/flight_maneuvers.gd")
var flight_maneuvers := FlightManeuvers.new()

var motor_response := Vector3.ZERO
var requested_acceleration := Vector3.ZERO


var controls_enabled: bool = true

var hardware_controller: Node

var target_altitude: float = 0.0
var desired_velocity := Vector3.ZERO

var spawn_transform: Transform3D
var reset_requested: bool = false
var recovery_requested: bool = false
var recovery_blocked: bool = false
var recovery_supported: bool = false

@onready var damage_system = $DamageSystem
@onready var drone_visual = $DroneVisual
@onready var crash_effects = $CrashEffects

var audio_lift_load: float = 0.0
var audio_horizontal_load: float = 0.0

func _ready() -> void:
	spawn_transform = global_transform

	var motor_audio := preload(
		"res://scripts/aircraft/drone_motor_audio.gd"
	).new()
	motor_audio.name = "DroneMotorAudio"
	add_child(motor_audio)
	target_altitude = global_position.y

	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0

	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 1.0

	can_sleep = true
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8

	damage_system.drone_destroyed.connect(
		on_aircraft_destroyed
	)

func _physics_process(delta: float) -> void:
	grid_pull_command = Vector3.ZERO
	if stored or reset_requested or damage_system.destroyed or not controls_enabled or not aircraft_state.is_flying() or flight_mode != FlightMode.SPORT:
		flight_maneuvers.reset()

	if stored or reset_requested or damage_system.destroyed:
		return

	if aircraft_state.current == AircraftState.State.DISARMED:
		return

	if aircraft_state.current == AircraftState.State.ARMED:
		if not controls_enabled:
			return

		if not (Input.is_physical_key_pressed(KEY_SPACE) or get_hardware_axis("throttle") > 0.2):
			return

		if not grounded:
			return

		can_sleep = false
		sleeping = false

		target_altitude = global_position.y + 0.5
		desired_velocity = Vector3.ZERO
		grid_previous_velocity = Vector3.ZERO
		motor_response = Vector3.ZERO
		flight_maneuvers.reset()
		desired_vertical_velocity = 0.0
		vertical_command_active = false
		requested_acceleration = Vector3.ZERO

		aircraft_state.transition_to(
			AircraftState.State.FLYING
		)

		print("[Aircraft] Takeoff")

	var input_direction := Vector3.ZERO
	var vertical_input := 0.0
	var yaw_input := 0.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_W):
		input_direction.z -= 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_S):
		input_direction.z += 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_A):
		input_direction.x -= 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_D):
		input_direction.x += 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_SPACE):
		vertical_input += 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_SHIFT):
		vertical_input -= 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_Q):
		yaw_input += 1.0

	if controls_enabled and Input.is_physical_key_pressed(KEY_E):
		yaw_input -= 1.0

	if controls_enabled:
		input_direction.x += get_hardware_axis("roll")
		input_direction.z -= get_hardware_axis("pitch")
		vertical_input += get_hardware_axis("throttle")
		yaw_input -= get_hardware_axis("yaw")

	vertical_input = clampf(vertical_input, -1.0, 1.0)
	yaw_input = clampf(yaw_input, -1.0, 1.0)

	if grounded and vertical_input < 0.0:
		grid_pull_session.release()
		aircraft_state.transition_to(
			AircraftState.State.ARMED
		)

		desired_velocity = Vector3.ZERO
		grid_previous_velocity = Vector3.ZERO
		motor_response = Vector3.ZERO
		flight_maneuvers.reset()
		desired_vertical_velocity = 0.0
		vertical_command_active = false
		requested_acceleration = Vector3.ZERO
		target_altitude = global_position.y

		can_sleep = true

		print("[Aircraft] Landed")
		return

	input_direction = input_direction.limit_length(1.0)

	var heading_vector := -global_transform.basis.z
	heading_vector.y = 0.0
	if heading_vector.length_squared() > 0.04:
		heading_vector = heading_vector.normalized()
	else:
		heading_vector = flight_maneuvers.forward_heading
	var horizontal_speed := Vector3(linear_velocity.x, 0.0, linear_velocity.z).dot(heading_vector)
	var hardware_connected: bool = is_instance_valid(hardware_controller) and bool(hardware_controller.connected)
	var hardware_gesture := hardware_connected and not (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_S))
	flight_maneuvers.update(
		delta,
		flight_mode == FlightMode.SPORT and controls_enabled and aircraft_state.is_flying(),
		-input_direction.z,
		vertical_input,
		horizontal_speed,
		heading_vector,
		hardware_connected,
		hardware_gesture,
		global_position.y,
		min_altitude,
		max_altitude
	)
	vertical_input = flight_maneuvers.vertical_input(vertical_input)


	if controls_enabled and aircraft_state.is_flying():
		grid_pull_command = (Basis(Vector3.UP, global_rotation.y) * input_direction + Vector3.UP * vertical_input).limit_length(1.0) * float(damage_system.get_power_factor())

	update_horizontal(
		input_direction,
		delta
	)

	update_altitude(
		vertical_input,
		delta
	)

	update_attitude(yaw_input)
	apply_motor_imbalance()
	apply_damaged_flight_dynamics(delta)

func update_horizontal(
	input_direction: Vector3,
	delta: float
) -> void:
	if flight_maneuvers.mode != FlightManeuvers.Mode.NONE:
		desired_velocity = Vector3.ZERO
		requested_acceleration = flight_maneuvers.braking_acceleration(linear_velocity, delta)
		motor_response = requested_acceleration
		var maneuver_power: float = clampf(damage_system.get_power_factor(), 0.0, 1.0)
		apply_central_force(motor_response * mass * maneuver_power)
		audio_horizontal_load = clampf(motor_response.length() / maxf(get_acceleration(), 0.001), 0.0, 1.0)
		return

	var sport := flight_mode == FlightMode.SPORT
	var speed := get_max_speed()
	var acceleration := get_acceleration()

	var braking := sport_braking if sport else normal_braking
	var steering := sport_turn_assist if sport else normal_turn_assist
	var response := sport_motor_response if sport else normal_motor_response

	var heading := Basis(Vector3.UP, global_rotation.y)
	var horizontal_velocity := Vector3(
		linear_velocity.x, 0.0, linear_velocity.z
	)

	var target_velocity := heading * input_direction * speed

	var has_input := input_direction.length_squared() > 0.001
	var correction := Vector3.ZERO

	if has_input:
		var direction := target_velocity.normalized()
		var forward_speed := horizontal_velocity.dot(direction)
		var lateral_velocity := horizontal_velocity - direction * forward_speed

		var target_speed := target_velocity.length()
		var forward_error := target_speed - forward_speed

		var forward_limit := acceleration

		if forward_speed < 0.0 or forward_error < 0.0:
			forward_limit = braking

		var forward_force := direction * clampf(
			forward_error * velocity_gain,
			-forward_limit,
			forward_limit
		)

		var lateral_force := (
			-lateral_velocity * 3.0
		).limit_length(steering)

		correction = forward_force + lateral_force
	else:
		correction = (
			-horizontal_velocity * velocity_gain
		).limit_length(braking)

	desired_velocity = target_velocity
	requested_acceleration = correction

	var blend := 1.0 - exp(-response * delta)

	motor_response = motor_response.lerp(
		correction, blend
	)

	var velocity_ratio := clampf(
		horizontal_velocity.length() / maxf(speed, 0.001),
		0.0, 1.0
	)

	var drag := horizontal_velocity * aerodynamic_drag * velocity_ratio
	var power: float = damage_system.get_power_factor()

	apply_central_force(
		(motor_response * power - drag) * mass
	)

	audio_horizontal_load = clampf(
		motor_response.length() / maxf(acceleration, 0.001),
		0.0, 1.0
	)

func update_altitude(
	vertical_input: float,
	delta: float
) -> void:
	var sport := flight_mode == FlightMode.SPORT

	var active_climb := (
		(sport_climb_speed if sport else climb_speed) * float(damage_system.get_climb_factor())
	)

	var active_descent := (
		sport_descent_speed if sport else descent_speed
	)

	var acceleration := (
		sport_vertical_acceleration if sport
		else normal_vertical_acceleration
	)

	var braking := (
		sport_vertical_braking if sport
		else normal_vertical_braking
	)

	var gravity: float = ProjectSettings.get_setting(
		"physics/3d/default_gravity"
	)

	var target_speed := 0.0
	var has_input := absf(vertical_input) > 0.05

	if has_input:
		vertical_command_active = true

		var speed_limit := (
			active_climb if vertical_input > 0.0
			else active_descent
		)

		target_speed = vertical_input * speed_limit

		target_altitude = global_position.y

	else:
		if vertical_command_active:
			vertical_command_active = false

			var stopping_distance := (
				linear_velocity.y * absf(linear_velocity.y)
				/ maxf(2.0 * braking, 0.001)
			)

			target_altitude = (
				global_position.y + stopping_distance
			)

		target_altitude = clampf(
			target_altitude,
			min_altitude,
			max_altitude
		)

		target_speed = clampf(
			(target_altitude - global_position.y) * altitude_gain,
			-active_descent,
			active_climb
		)

	# Slow down near the configured altitude limits.
	var upper_distance := maxf(
		max_altitude - global_position.y, 0.0
	)

	var lower_distance := maxf(
		global_position.y - min_altitude, 0.0
	)

	target_speed = clampf(
		target_speed,
		-sqrt(2.0 * braking * lower_distance),
		sqrt(2.0 * braking * upper_distance)
	)

	# Damaged motors cannot maintain altitude perfectly.
	var damage_severity := get_flight_damage_severity()

	if damage_severity > 0.0:
		var sink := damage_sink_speed * damage_severity
		var climb_input := maxf(vertical_input, 0.0)

		if not has_input:
			target_altitude = global_position.y
			target_speed = -sink
		else:
			target_speed -= sink * (1.0 - climb_input)

		target_speed = clampf(
			target_speed,
			-active_descent,
			active_climb
		)

	# Respect altitude limits after damage correction.
	target_speed = clampf(
		target_speed,
		-sqrt(2.0 * braking * lower_distance),
		sqrt(2.0 * braking * upper_distance)
	)

	var rate := acceleration if has_input else braking

	rate *= 1.0 - damage_severity * damage_control_loss

	if target_speed * linear_velocity.y < 0.0:
		rate = braking

	desired_vertical_velocity = move_toward(
		desired_vertical_velocity,
		target_speed,
		rate * delta
	)

	var velocity_error := (
		desired_vertical_velocity - linear_velocity.y
	)

	var vertical_correction := clampf(
		velocity_error * vertical_gain,
		-braking,
		acceleration
	)

	var lift := mass * (
		gravity + vertical_correction
	)

	var max_lift := mass * gravity * 2.5

	lift = clampf(lift, 0.0, max_lift)

	var power: float = damage_system.get_lift_factor()

	var vertical_alignment := clampf(
		global_transform.basis.y.normalized().dot(Vector3.UP),
		0.0, 1.0
	)

	# Compensate tilt within available motor thrust.
	lift = minf(
		lift / maxf(vertical_alignment, 0.35),
		max_lift
	)

	var effective_lift := lift * power * vertical_alignment

	audio_lift_load = clampf(
		lift * power / maxf(max_lift, 0.001),
		0.0,
		1.0
	)

	apply_central_force(
		Vector3.UP * effective_lift
	)

func update_attitude(yaw_input: float) -> void:
	# dynamic_attitude_v3
	var sport := flight_mode == FlightMode.SPORT

	var gravity: float = ProjectSettings.get_setting(
		"physics/3d/default_gravity"
	)

	var acceleration := Vector3(
		motor_response.x,
		0.0,
		motor_response.z
	)

	var tilt_limit := deg_to_rad(get_max_tilt())

	# Reduce excessive inclination while climbing.
	var climb_ratio := clampf(
		linear_velocity.y / 5.0,
		0.0,
		1.0
	)

	var climb_tilt := deg_to_rad(
		45.0 if sport else 30.0
	)

	tilt_limit = lerpf(
		tilt_limit,
		climb_tilt,
		climb_ratio
	)

	var tilt_angle := minf(
		atan2(acceleration.length(), gravity),
		tilt_limit
	)

	var target_up := Vector3.UP

	if acceleration.length_squared() > 0.0025:
		target_up = (
			Vector3.UP * cos(tilt_angle) +
			acceleration.normalized() * sin(tilt_angle)
		).normalized()

	target_up = flight_maneuvers.target_up(target_up)

	var correction := (
		global_transform.basis.y.normalized().cross(target_up)
	)

	var damping := Vector3(
		angular_velocity.x,
		0.0,
		angular_velocity.z
	) * angular_damping

	apply_torque(
		(correction * stabilization - damping) * float(damage_system.get_stability_factor())
	)

	var target_yaw_rate := yaw_input * yaw_speed
	var yaw_error := target_yaw_rate - angular_velocity.y

	apply_torque(
		Vector3.UP * yaw_error * yaw_gain * float(damage_system.get_stability_factor())
	)

func get_max_speed() -> float:
	if flight_mode == FlightMode.SPORT:
		return sport_speed

	return normal_speed

func get_acceleration() -> float:
	if flight_mode == FlightMode.SPORT:
		return sport_acceleration

	return normal_acceleration

func get_max_tilt() -> float:
	if flight_mode == FlightMode.SPORT:
		return sport_tilt

	return normal_tilt

func get_flight_mode() -> String:
	if flight_mode == FlightMode.SPORT:
		return "SPORT"

	return "NORMAL"

func _unhandled_key_input(event: InputEvent) -> void:
	if not controls_enabled:
		return

	if event is InputEventKey:
		if not event.pressed or event.echo:
			return

		match event.physical_keycode:
			KEY_F:
				toggle_arming()
				get_viewport().set_input_as_handled()

			KEY_M:
				toggle_flight_mode()
				get_viewport().set_input_as_handled()

			KEY_U:
				if can_recover_upright():
					recovery_requested = true
					sleeping = false
				get_viewport().set_input_as_handled()

			KEY_T:
				reset_requested = true
				sleeping = false
				get_viewport().set_input_as_handled()

func toggle_flight_mode() -> void:
	if flight_mode == FlightMode.NORMAL:
		flight_mode = FlightMode.SPORT
	else:
		flight_mode = FlightMode.NORMAL

	print("Flight mode: ", get_flight_mode())

func _integrate_forces(
	state: PhysicsDirectBodyState3D
) -> void:
	if stored:
		grid_pull_session.release()
		return

	update_ground_contact(state)
	update_recovery_support(state)

	if recovery_requested:
		grid_pull_session.release()
		recovery_requested = false

		if not reset_requested and recover_upright(state):
			clear_scrape_contact()
			return

	if not reset_requested:
		detect_impacts(state)
		stabilize_ground_rest(state)
		return

	grid_pull_session.release()
	aircraft_state.reset()
	can_sleep = true
	grounded = false
	damage_system.repair()
	crash_effects.repair()
	previous_audio_contact_id = 0
	previous_audio_impulse = 0.0
	last_contact_audio_ms = -10000
	clear_scrape_contact()
	drone_visual.repair_visual()

	state.transform = spawn_transform
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO

	desired_velocity = Vector3.ZERO
	grid_previous_velocity = Vector3.ZERO
	motor_response = Vector3.ZERO
	flight_maneuvers.reset()
	desired_vertical_velocity = 0.0
	vertical_command_active = false
	requested_acceleration = Vector3.ZERO
	target_altitude = spawn_transform.origin.y

	reset_requested = false

	reset_physics_interpolation.call_deferred()


var previous_audio_contact_id: int = 0
var previous_audio_impulse: float = 0.0
var last_contact_audio_ms: int = -10000

const SCRAPE_START_SPEED := 0.60
const SCRAPE_KEEP_SPEED := 0.40
const SCRAPE_MAX_IMPULSE := 0.85
const SCRAPE_REFRESH_MS := 100
const SCRAPE_RELEASE_MS := 110

var scrape_contact_active: bool = false
var last_scrape_contact_ms: int = -10000
var last_scrape_update_ms: int = -10000


# power_grid_contact_v1
var grid_previous_velocity := Vector3.ZERO # cable_pull_only_v1
const GridPullSession = preload("res://scripts/environment/infrastructure/power_grid_pull_session.gd")
var grid_pull_session := GridPullSession.new()
var grid_pull_command := Vector3.ZERO


func detect_impacts(
	state: PhysicsDirectBodyState3D
) -> void:
	# Keep the previous solver step's speed; contact resolution may already have slowed the drone.
	var grid_motion := grid_previous_velocity
	grid_previous_velocity = state.linear_velocity
	var grid_speed_squared := 0.0
	if state.get_contact_count() > 0:
		if grid_previous_velocity.length_squared() > grid_motion.length_squared():
			grid_motion = grid_previous_velocity
		grid_speed_squared = grid_motion.length_squared()
	var strongest := 0.0
	var impact_position := Vector3.ZERO
	var candidate: StaticBody3D = null
	var candidate_position := Vector3.ZERO
	var candidate_speed := 0.0
	var candidate_motion := Vector3.ZERO
	var best_score := -1.0
	var active_cable := grid_pull_session.active_cable()
	var strongest_collider_id: int = 0
	var strongest_normal := Vector3.ZERO
	var scrape_speed_squared := 0.0
	var scrape_position := Vector3.ZERO
	var scrape_min_speed := SCRAPE_KEEP_SPEED if scrape_contact_active else SCRAPE_START_SPEED
	var scrape_min_speed_squared := scrape_min_speed * scrape_min_speed

	for i in range(state.get_contact_count()):
		var impulse := state.get_contact_impulse(i)
		var intensity := impulse.length() / mass

		# Only actual cable contacts can start a pull. No world scans or proximity sensors.
		var collider := state.get_contact_collider_object(i)
		if collider is StaticBody3D and collider.is_in_group("interactive_power_grid") and not bool(collider.get("pole")) and not bool(collider.get("disabled")):
			var speed := maxf(sqrt(grid_speed_squared), intensity)
			var motion := grid_motion if grid_speed_squared >= 0.04 else -impulse / mass
			var score := intensity + (100000.0 if collider == active_cable else 0.0)
			var confirmed := intensity >= 0.05 or collider == active_cable or (speed < 2.0 and intensity > 0.005 and grid_pull_command.length_squared() > 0.01)
			if confirmed and score > best_score:
				best_score = score
				candidate = collider
				candidate_position = state.get_contact_local_position(i)
				candidate_speed = speed
				candidate_motion = motion

		if intensity > strongest:
			strongest = intensity
			strongest_collider_id = state.get_contact_collider_id(i)
			strongest_normal = state.get_contact_local_normal(i)

			impact_position = state.transform.affine_inverse() * (
				state.get_contact_local_position(i)
			)

	# Do not start a scrape on the physics step of a damaging impact.
	if strongest <= damage_system.impact_threshold and scrape_speed_squared > 0.0:
		update_scrape_contact(sqrt(scrape_speed_squared), scrape_position)
	else:
		update_scrape_contact(0.0, Vector3.ZERO)

	# A separate sound gate catches low impulses and repeated bounces.
	# Track the strongest contact without creating arrays or extra callbacks.
	var new_contact := strongest_collider_id != 0 and strongest_collider_id != previous_audio_contact_id
	var impulse_peak := strongest >= previous_audio_impulse + 0.20
	previous_audio_contact_id = strongest_collider_id
	previous_audio_impulse = strongest

	if strongest >= 0.20:
		var moving := state.linear_velocity.length_squared() > 0.0225 or state.angular_velocity.length_squared() > 0.0625
		if new_contact or impulse_peak or (moving and strongest >= 0.42) or strongest > damage_system.impact_threshold:
			var now := Time.get_ticks_msec()
			if now - last_contact_audio_ms >= 100:
				last_contact_audio_ms = now
				var ground_or_tumble := strongest_normal.dot(Vector3.UP) > 0.55 or state.angular_velocity.length_squared() > 0.64
				crash_effects.call_deferred(
					"register_contact_audio",
					strongest,
					state.transform * impact_position,
					ground_or_tumble
				)

	if candidate != null or active_cable != null:
		grid_pull_session.update(candidate, candidate_position, candidate_speed, candidate_motion, grid_pull_command, state.transform.origin, state.linear_velocity, state.step)

	if strongest <= damage_system.impact_threshold:
		return

	var previous_count: int = damage_system.impact_count

	damage_system.register_impact(
		strongest,
		impact_position
	)

	if damage_system.impact_count != previous_count:
		crash_effects.call_deferred(
			"register_crash",
			strongest,
			state.transform * impact_position
		)

		crash_effects.call_deferred(
			"update_motors",
			damage_system.motor_health.duplicate()
		)

		drone_visual.call_deferred(
			"update_damage",
			damage_system.integrity,
			damage_system.motor_health
		)

# Called only by the existing collision callback. At most 10 refreshes/sec.
func update_scrape_contact(speed: float, world_position: Vector3) -> void:
	if speed <= 0.0 and not scrape_contact_active:
		return

	var now := Time.get_ticks_msec()
	if speed > 0.0:
		last_scrape_contact_ms = now
		if not scrape_contact_active or now - last_scrape_update_ms >= SCRAPE_REFRESH_MS:
			last_scrape_update_ms = now
			crash_effects.call_deferred("register_scrape_audio", speed, world_position)
		scrape_contact_active = true
	elif now - last_scrape_contact_ms >= SCRAPE_RELEASE_MS:
		clear_scrape_contact()


func clear_scrape_contact() -> void:
	if scrape_contact_active:
		crash_effects.call_deferred("stop_scrape_audio")
	scrape_contact_active = false
	last_scrape_contact_ms = -10000
	last_scrape_update_ms = -10000


func get_integrity() -> float:
	return damage_system.integrity

func get_damage_status() -> String:
	return damage_system.get_status()

func get_motor_health() -> Array:
	return damage_system.motor_health


func apply_motor_imbalance() -> void:
	if stored or grounded or damage_system.destroyed:
		return

	if not aircraft_state.is_flying():
		return

	var motors: Array = damage_system.motor_health

	var positions: Array[Vector3] = [
		Vector3(-0.73, 0, -0.67),
		Vector3(0.73, 0, -0.67),
		Vector3(-0.73, 0, 0.67),
		Vector3(0.73, 0, 0.67)
	]

	var severity := get_flight_damage_severity()
	var imbalance := Vector3.ZERO

	var strength := lerpf(2.0, 6.0, severity)

	for i in range(4):
		var loss := 1.0 - float(motors[i]) / 100.0

		imbalance += (positions[i] * 0.30).cross(
			Vector3.DOWN * loss * strength
		)

	apply_torque(
		global_transform.basis * imbalance
	)


func get_camera_shake() -> float:
	return crash_effects.get_shake_strength()


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		grid_pull_session.release()
		grid_pull_command = Vector3.ZERO
		flight_maneuvers.reset()


func update_ground_contact(
	state: PhysicsDirectBodyState3D
) -> void:
	grounded = false

	if state.linear_velocity.length() > 0.8:
		return

	if state.transform.basis.y.dot(Vector3.UP) < 0.95:
		return

	for i in range(state.get_contact_count()):
		var normal := state.get_contact_local_normal(i)

		if normal.dot(Vector3.UP) > 0.8:
			grounded = true
			return


func toggle_arming() -> void:
	if damage_system.destroyed:
		print("[Aircraft] Cannot arm: destroyed")
		return

	match aircraft_state.current:
		AircraftState.State.DISARMED:
			if not grounded:
				print("[Aircraft] Cannot arm: not grounded")
				return

			aircraft_state.transition_to(
				AircraftState.State.ARMED
			)

			can_sleep = true

			print("[Aircraft] Motors armed")

		AircraftState.State.ARMED:
			if not grounded:
				return

			aircraft_state.transition_to(
				AircraftState.State.DISARMED
			)

			can_sleep = true

			print("[Aircraft] Motors disarmed")

		AircraftState.State.FLYING:
			print("[Aircraft] Land before disarming")


func on_aircraft_destroyed() -> void:
	grid_pull_session.release()
	grid_pull_command = Vector3.ZERO
	flight_maneuvers.reset()
	aircraft_state.transition_to(
		AircraftState.State.DESTROYED
	)

	can_sleep = true

	print("[Aircraft] Destroyed")


func get_aircraft_status() -> String:
	return aircraft_state.get_status()


func is_flying() -> bool:
	return aircraft_state.is_flying()


func get_rotor_power() -> float:
	match aircraft_state.current:
		AircraftState.State.ARMED:
			return 0.15

		AircraftState.State.FLYING:
			return 1.0

	return 0.0



func can_be_collected() -> bool:
	return (
		not stored
		and not reset_requested
		and aircraft_state.current == AircraftState.State.DISARMED
		and grounded
		and linear_velocity.length() < 0.5
		and angular_velocity.length() < 0.5
	)


func store_equipment() -> bool:
	if not can_be_collected():
		return false

	clear_scrape_contact()
	grid_pull_session.release()
	grid_pull_command = Vector3.ZERO
	stored = true
	controls_enabled = false

	saved_collision_layer = collision_layer
	saved_collision_mask = collision_mask

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	desired_velocity = Vector3.ZERO
	grid_previous_velocity = Vector3.ZERO
	motor_response = Vector3.ZERO
	flight_maneuvers.reset()
	desired_vertical_velocity = 0.0
	vertical_command_active = false
	requested_acceleration = Vector3.ZERO

	freeze = true
	collision_layer = 0
	collision_mask = 0

	grounded = false
	hide()

	print("[Aircraft] Stored")

	return true


var last_launch_position: Vector3 = Vector3.ZERO
var has_launch_position: bool = false


func get_launch_position() -> Vector3:
	return last_launch_position


func deploy_equipment(pose: Transform3D) -> bool:
	if not stored:
		return false

	global_transform = pose

	last_launch_position = pose.origin
	has_launch_position = true

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	desired_velocity = Vector3.ZERO
	grid_previous_velocity = Vector3.ZERO
	motor_response = Vector3.ZERO
	flight_maneuvers.reset()
	desired_vertical_velocity = 0.0
	vertical_command_active = false
	requested_acceleration = Vector3.ZERO

	target_altitude = pose.origin.y
	grounded = false

	collision_layer = saved_collision_layer
	collision_mask = saved_collision_mask

	stored = false
	freeze = false
	sleeping = false

	reset_physics_interpolation()
	show()

	print("[Aircraft] Deployed")

	return true


func is_stored() -> bool:
	return stored


func is_tipped_over() -> bool:
	return (
		not stored
		and not damage_system.destroyed
		and global_transform.basis.y.normalized().dot(Vector3.UP)
			< 0.5
	)


func can_recover_upright() -> bool:
	return (
		is_tipped_over()
		and not reset_requested
		and recovery_supported
		and linear_velocity.length() < 0.5
		and angular_velocity.length() < 0.5
	)


func update_recovery_support(
	state: PhysicsDirectBodyState3D
) -> void:
	recovery_supported = false

	for i in range(state.get_contact_count()):
		var normal := state.get_contact_local_normal(i)

		if normal.dot(Vector3.UP) > 0.8:
			recovery_supported = true
			return


func recover_upright(
	state: PhysicsDirectBodyState3D
) -> bool:
	if not can_recover_upright():
		return false

	var collision: CollisionShape3D = $Collision

	var box := collision.shape as BoxShape3D

	if box == null:
		recovery_blocked = true
		return false

	var space := state.get_space_state()
	var origin := state.transform.origin
	var upright_basis := Basis(Vector3.UP, global_rotation.y)

	var offsets: Array[Vector3] = [Vector3.ZERO]

	for radius in [0.25, 0.5, 0.75, 1.0]:
		for direction in range(8):
			var angle := float(direction) * TAU / 8.0

			offsets.append(
				Vector3(cos(angle), 0.0, sin(angle))
				* float(radius)
			)

	var found := false
	var position := origin
	var pose := Transform3D(upright_basis, origin)

	for offset in offsets:
		var candidate := origin + offset

		var ray := PhysicsRayQueryParameters3D.create(
			candidate + Vector3.UP * 0.1,
			candidate + Vector3.DOWN * 2.0,
			collision_mask,
			[get_rid()]
		)

		var surface := space.intersect_ray(ray)

		if surface.is_empty():
			continue

		var normal: Vector3 = surface["normal"]

		if normal.dot(Vector3.UP) < 0.95:
			continue

		var surface_position: Vector3 = surface["position"]

		var candidate_position := Vector3(
			candidate.x,
			surface_position.y + box.size.y * 0.5 + 0.08,
			candidate.z
		)

		var candidate_pose := Transform3D(
			upright_basis,
			candidate_position
		)

		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = collision.shape
		query.transform = candidate_pose * collision.transform
		query.collision_mask = collision_mask
		query.exclude = [get_rid()]
		query.margin = 0.02

		var hits := space.intersect_shape(query, 1)

		if not hits.is_empty():
			if offset == Vector3.ZERO:
				print(
					"[Aircraft] Recovery obstacle: ",
					hits[0].get("collider")
				)

			continue

		if offset != Vector3.ZERO:
			var movement_ray := PhysicsRayQueryParameters3D.create(
				origin,
				candidate,
				collision_mask,
				[get_rid()]
			)

			if not space.intersect_ray(movement_ray).is_empty():
				continue

		position = candidate_position
		pose = candidate_pose
		found = true

		print("[Aircraft] Recovery offset: ", offset)

		break

	if not found:
		recovery_blocked = true
		print("[Aircraft] No safe recovery position found")
		return false

	if aircraft_state.current == AircraftState.State.FLYING:
		aircraft_state.transition_to(AircraftState.State.ARMED)

	if aircraft_state.current == AircraftState.State.ARMED:
		aircraft_state.transition_to(AircraftState.State.DISARMED)

	state.transform = pose
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO

	desired_velocity = Vector3.ZERO
	grid_previous_velocity = Vector3.ZERO
	motor_response = Vector3.ZERO
	flight_maneuvers.reset()
	desired_vertical_velocity = 0.0
	vertical_command_active = false
	requested_acceleration = Vector3.ZERO
	target_altitude = position.y
	grounded = false
	recovery_supported = false
	recovery_blocked = false

	reset_physics_interpolation.call_deferred()

	can_sleep = true

	print("[Aircraft] Upright recovery completed")

	return true



func stabilize_ground_rest(
	state: PhysicsDirectBodyState3D
) -> void:
	if stored or damage_system.destroyed:
		return

	if not grounded:
		return

	if aircraft_state.current not in [
		AircraftState.State.DISARMED,
		AircraftState.State.ARMED
	]:
		return

	if state.linear_velocity.length() > 0.25:
		return

	if state.angular_velocity.length() > 0.25:
		return

	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO
	desired_velocity = Vector3.ZERO
	grid_previous_velocity = Vector3.ZERO
	motor_response = Vector3.ZERO
	flight_maneuvers.reset()
	desired_vertical_velocity = 0.0
	vertical_command_active = false
	requested_acceleration = Vector3.ZERO
	target_altitude = state.transform.origin.y
	clear_scrape_contact()
	state.sleeping = true


func set_hardware_controller(controller: Node) -> void:
	hardware_controller = controller


func get_hardware_axis(axis: String) -> float:
	if not controls_enabled:
		return 0.0

	if not is_instance_valid(hardware_controller):
		return 0.0

	if not hardware_controller.connected:
		return 0.0

	return float(hardware_controller.get(axis))


func get_audio_motor_power() -> float:
	if stored or reset_requested or damage_system.destroyed:
		return 0.0

	match aircraft_state.current:
		AircraftState.State.ARMED:
			return 0.15

		AircraftState.State.FLYING:
			var motor_load := clampf(
				audio_lift_load + audio_horizontal_load * 0.18,
				0.0,
				1.0
			)

			var health_factor := clampf(
				float(damage_system.get_power_factor()),
				0.0,
				1.0
			)

			return clampf(
				0.15 + 0.85 * sqrt(motor_load * health_factor),
				0.15,
				1.0
			)

	return 0.0


func _exit_tree() -> void:
	grid_pull_session.release()



func get_flight_damage_severity() -> float:
	return damage_system.get_critical_flight_factor()


func apply_damaged_flight_dynamics(delta: float) -> void:
	if stored or grounded or damage_system.destroyed:
		return

	if not aircraft_state.is_flying():
		return

	var damage_ratio := clampf(
		(100.0 - float(damage_system.integrity)) / 100.0,
		0.0, 1.0
	)

	if damage_ratio <= 0.001:
		damage_flight_phase = 0.0
		return

	var severity := get_flight_damage_severity()
	var motors: Array = damage_system.motor_health

	var front_left := 1.0 - float(motors[0]) / 100.0
	var front_right := 1.0 - float(motors[1]) / 100.0
	var rear_left := 1.0 - float(motors[2]) / 100.0
	var rear_right := 1.0 - float(motors[3]) / 100.0

	var drift := Vector3(
		front_right + rear_right - front_left - rear_left,
		0.0,
		rear_left + rear_right - front_left - front_right
	) * 0.5

	var heading := Basis(
		Vector3.UP,
		global_rotation.y
	)

	# Directional drift remains active below 50% damage.
	var drift_strength := lerpf(
		0.8, 1.5, severity
	)

	apply_central_force(
		heading * drift.limit_length(1.0)
		* damage_drift_acceleration
		* drift_strength * mass
	)

	# No irregular oscillation before critical damage.
	if severity <= 0.001:
		damage_flight_phase = 0.0
		return

	damage_flight_phase += delta

	var wave_x := (
		sin(damage_flight_phase * 2.1)
		+ sin(damage_flight_phase * 4.7) * 0.35
	)

	var wave_z := (
		sin(damage_flight_phase * 1.7 + 1.2)
		+ sin(damage_flight_phase * 3.3) * 0.35
	)

	var disturbance := Vector3(
		wave_x, 0.0, wave_z
	) * severity * 0.25

	apply_central_force(
		heading * disturbance
		* damage_drift_acceleration * mass
	)

	var oscillation := Vector3(
		wave_x, 0.0, wave_z
	) * damage_oscillation_torque * severity

	var yaw_imbalance := (
		front_left + rear_right
		- front_right - rear_left
	) * 0.5

	oscillation.y = (
		yaw_imbalance
		+ sin(damage_flight_phase * 1.3) * 0.2
	) * damage_yaw_torque * severity

	apply_torque(heading * oscillation)
