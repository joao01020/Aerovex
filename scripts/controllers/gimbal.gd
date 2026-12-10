extends Camera3D

@export var min_pitch: float = -90.0
@export var max_pitch: float = 20.0
@export var movement_speed: float = 45.0
@export var smoothness: float = 8.0

var stabilization_enabled: bool = true
var target_pitch: float = 0.0
var current_pitch: float = 0.0

var drone: Node3D
var mount_position: Vector3

func _ready() -> void:
	drone = get_parent() as Node3D
	mount_position = position

func _process(delta: float) -> void:
	if not is_instance_valid(drone):
		return

	if is_current():
		process_controls(delta)

	var weight := 1.0 - exp(-smoothness * delta)

	current_pitch = lerpf(
		current_pitch,
		target_pitch,
		weight
	)

	var mount := drone.global_transform
	var camera_position := mount * mount_position

	var pitch_basis := Basis(
		Vector3.RIGHT,
		deg_to_rad(current_pitch)
	)

	var desired_basis: Basis

	if stabilization_enabled:
		var forward := -mount.basis.z
		var yaw := atan2(-forward.x, -forward.z)

		var heading_basis := Basis(
			Vector3.UP,
			yaw
		)

		desired_basis = heading_basis * pitch_basis
	else:
		desired_basis = mount.basis * pitch_basis

	global_transform = Transform3D(
		desired_basis.orthonormalized(),
		camera_position
	)

func process_controls(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_UP):
		target_pitch += movement_speed * delta

	if Input.is_physical_key_pressed(KEY_DOWN):
		target_pitch -= movement_speed * delta

	target_pitch = clampf(
		target_pitch,
		min_pitch,
		max_pitch
	)

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_current():
		return

	if event is InputEventKey:
		if not event.pressed or event.echo:
			return

		match event.physical_keycode:
			KEY_G:
				stabilization_enabled = not stabilization_enabled
				get_viewport().set_input_as_handled()

			KEY_R:
				target_pitch = 0.0
				get_viewport().set_input_as_handled()

func get_gimbal_angle() -> float:
	return current_pitch

func get_gimbal_mode() -> String:
	if stabilization_enabled:
		return "STABILIZED"

	return "FOLLOW"
