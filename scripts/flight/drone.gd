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

@export var normal_speed: float = 8.0
@export var sport_speed: float = 18.0

@export var normal_acceleration: float = 4.0
@export var sport_acceleration: float = 10.0

@export var normal_tilt: float = 20.0
@export var sport_tilt: float = 35.0

@export var climb_speed: float = 4.0
@export var descent_speed: float = 3.0

@export var min_altitude: float = -20.0
@export var max_altitude: float = 150.0

@export var altitude_gain: float = 2.0
@export var vertical_gain: float = 5.0
@export var velocity_gain: float = 3.0

@export var stabilization: float = 15.0
@export var angular_damping: float = 5.0
@export var yaw_speed: float = 1.5
@export var yaw_gain: float = 5.0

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

func _ready() -> void:
	spawn_transform = global_transform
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
		aircraft_state.transition_to(
			AircraftState.State.ARMED
		)

		desired_velocity = Vector3.ZERO
		target_altitude = global_position.y

		can_sleep = true

		print("[Aircraft] Landed")
		return

	input_direction = input_direction.limit_length(1.0)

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

func update_horizontal(
	input_direction: Vector3,
	delta: float
) -> void:
	var speed := get_max_speed()
	var acceleration := get_acceleration()

	var heading := Basis(
		Vector3.UP,
		global_rotation.y
	)

	var target_velocity := (
		heading * input_direction * speed
	)

	desired_velocity = desired_velocity.move_toward(
		target_velocity,
		acceleration * delta
	)

	var horizontal_velocity := Vector3(
		linear_velocity.x,
		0.0,
		linear_velocity.z
	)

	var velocity_error := (
		desired_velocity - horizontal_velocity
	)

	var correction := (
		velocity_error * velocity_gain
	)

	correction = correction.limit_length(
		acceleration
	)

	apply_central_force(
		correction * mass * damage_system.get_power_factor()
	)

func update_altitude(
	vertical_input: float,
	delta: float
) -> void:
	var vertical_limit := (
		climb_speed if vertical_input >= 0.0
		else descent_speed
	)

	target_altitude += (
		vertical_input * vertical_limit * delta
	)

	target_altitude = clampf(
		target_altitude,
		min_altitude,
		max_altitude
	)

	# Prevent excessive accumulated altitude error.
	target_altitude = clampf(
		target_altitude,
		global_position.y - 2.0,
		global_position.y + 2.0
	)

	var altitude_error := (
		target_altitude - global_position.y
	)

	var target_vertical_speed := clampf(
		altitude_error * altitude_gain,
		-descent_speed,
		climb_speed
	)

	var velocity_error := (
		target_vertical_speed - linear_velocity.y
	)

	var gravity: float = ProjectSettings.get_setting(
		"physics/3d/default_gravity"
	)

	var lift := mass * (
		gravity + velocity_error * vertical_gain
	)

	lift = clampf(
		lift,
		0.0,
		mass * gravity * 2.5
	)

	apply_central_force(
		Vector3.UP * lift * damage_system.get_power_factor()
	)

func update_attitude(yaw_input: float) -> void:
	var heading := Basis(
		Vector3.UP,
		global_rotation.y
	)

	var horizontal_velocity := Vector3(
		linear_velocity.x,
		0.0,
		linear_velocity.z
	)

	var acceleration_request := (
		desired_velocity - horizontal_velocity
	) * velocity_gain

	var local_acceleration := (
		heading.inverse() * acceleration_request
	)

	var tilt_limit := deg_to_rad(
		get_max_tilt()
	)

	var target_pitch := clampf(
		local_acceleration.z / get_acceleration(),
		-1.0,
		1.0
	) * tilt_limit

	var target_roll := -clampf(
		local_acceleration.x / get_acceleration(),
		-1.0,
		1.0
	) * tilt_limit

	var target_basis := Basis.from_euler(
		Vector3(
			target_pitch,
			global_rotation.y,
			target_roll
		)
	)

	var correction := (
		global_transform.basis.y.cross(
			target_basis.y
		)
	)

	var damping := Vector3(
		angular_velocity.x,
		0.0,
		angular_velocity.z
	) * angular_damping

	apply_torque(
		correction * stabilization - damping
	)

	var target_yaw_rate := yaw_input * yaw_speed

	var yaw_error := (
		target_yaw_rate - angular_velocity.y
	)

	apply_torque(
		Vector3.UP * yaw_error * yaw_gain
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
		return

	update_ground_contact(state)
	update_recovery_support(state)

	if recovery_requested:
		recovery_requested = false

		if not reset_requested and recover_upright(state):
			return

	if not reset_requested:
		detect_impacts(state)
		stabilize_ground_rest(state)
		return

	aircraft_state.reset()
	can_sleep = true
	grounded = false
	damage_system.repair()
	crash_effects.repair()
	drone_visual.repair_visual()

	state.transform = spawn_transform
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO

	desired_velocity = Vector3.ZERO
	target_altitude = spawn_transform.origin.y

	reset_requested = false

	reset_physics_interpolation.call_deferred()


func detect_impacts(
	state: PhysicsDirectBodyState3D
) -> void:
	var strongest := 0.0
	var impact_position := Vector3.ZERO

	for i in range(state.get_contact_count()):
		var impulse := state.get_contact_impulse(i)
		var intensity := impulse.length() / mass

		if intensity > strongest:
			strongest = intensity

			impact_position = state.transform.affine_inverse() * (
				state.get_contact_local_position(i)
			)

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

func get_integrity() -> float:
	return damage_system.integrity

func get_damage_status() -> String:
	return damage_system.get_status()

func get_motor_health() -> Array:
	return damage_system.motor_health


func apply_motor_imbalance() -> void:
	var motors: Array = damage_system.motor_health

	var positions: Array[Vector3] = [
		Vector3(-0.73, 0, -0.67),
		Vector3(0.73, 0, -0.67),
		Vector3(-0.73, 0, 0.67),
		Vector3(0.73, 0, 0.67)
	]

	var imbalance := Vector3.ZERO

	for i in range(4):
		var loss := 1.0 - float(motors[i]) / 100.0

		imbalance += positions[i].cross(
			Vector3.DOWN * loss * 12.0
		)

	apply_torque(
		global_transform.basis * imbalance
	)

func get_camera_shake() -> float:
	return crash_effects.get_shake_strength()


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled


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

	stored = true
	controls_enabled = false

	saved_collision_layer = collision_layer
	saved_collision_mask = collision_mask

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	desired_velocity = Vector3.ZERO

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
	target_altitude = state.transform.origin.y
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
