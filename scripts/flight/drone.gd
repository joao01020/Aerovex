extends RigidBody3D

@export var thrust: float = 18.0
@export var movement_force: float = 8.0
@export var rotation_force: float = 3.0

func _physics_process(_delta: float) -> void:
	var direction := Vector3.ZERO

	if Input.is_physical_key_pressed(KEY_SPACE):
		apply_central_force(Vector3.UP * thrust)

	if Input.is_physical_key_pressed(KEY_W):
		direction.z -= 1.0

	if Input.is_physical_key_pressed(KEY_S):
		direction.z += 1.0

	if Input.is_physical_key_pressed(KEY_A):
		direction.x -= 1.0

	if Input.is_physical_key_pressed(KEY_D):
		direction.x += 1.0

	if direction.length() > 0.0:
		apply_central_force(
			global_transform.basis * direction.normalized()
			* movement_force
		)

	if Input.is_physical_key_pressed(KEY_Q):
		apply_torque(Vector3.UP * rotation_force)

	if Input.is_physical_key_pressed(KEY_E):
		apply_torque(Vector3.DOWN * rotation_force)
