extends RigidBody3D

@export var movement_force: float = 8.0
@export var climb_force: float = 7.0
@export var rotation_force: float = 3.0
@export var tilt_angle: float = 15.0
@export var stabilization: float = 12.0
@export var rotor_speed: float = 45.0

func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	var vertical_input := 0.0
	var yaw_input := 0.0

	if Input.is_physical_key_pressed(KEY_W):
		direction.z -= 1.0

	if Input.is_physical_key_pressed(KEY_S):
		direction.z += 1.0

	if Input.is_physical_key_pressed(KEY_A):
		direction.x -= 1.0

	if Input.is_physical_key_pressed(KEY_D):
		direction.x += 1.0

	if Input.is_physical_key_pressed(KEY_SPACE):
		vertical_input += 1.0

	if Input.is_physical_key_pressed(KEY_SHIFT):
		vertical_input -= 1.0

	if Input.is_physical_key_pressed(KEY_Q):
		yaw_input += 1.0

	if Input.is_physical_key_pressed(KEY_E):
		yaw_input -= 1.0

	direction = direction.normalized()

	# Compensate gravity and stabilize vertical velocity.
	var gravity: float = ProjectSettings.get_setting(
		"physics/3d/default_gravity"
	)

	var lift := mass * gravity
	lift += vertical_input * climb_force
	lift -= linear_velocity.y * 3.0

	apply_central_force(Vector3.UP * lift)

	# Horizontal movement relative to heading.
	var heading := Basis(Vector3.UP, rotation.y)

	apply_central_force(
		heading * direction * movement_force
	)

	# Yaw control.
	apply_torque(Vector3.UP * yaw_input * rotation_force)

	# Automatic pitch and roll stabilization.
	var target_pitch := direction.z * deg_to_rad(tilt_angle)
	var target_roll := -direction.x * deg_to_rad(tilt_angle)

	var target_basis := Basis.from_euler(
		Vector3(target_pitch, rotation.y, target_roll)
	)

	var correction := (
		global_transform.basis.y.cross(target_basis.y)
	)

	var damping := Vector3(
		angular_velocity.x,
		0.0,
		angular_velocity.z
	) * 4.0

	apply_torque(correction * stabilization - damping)

	# Visual rotor rotation.
	$Rotor1.rotate_y(rotor_speed * delta)
	$Rotor2.rotate_y(-rotor_speed * delta)
	$Rotor3.rotate_y(-rotor_speed * delta)
	$Rotor4.rotate_y(rotor_speed * delta)
