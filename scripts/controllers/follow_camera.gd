extends Camera3D

@export var target: Node3D
@export var distance: float = 4.5
@export var height: float = 2.0
@export var smoothness: float = 5.0

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return

	var heading := Basis(Vector3.UP, target.rotation.y)

	var offset := heading * Vector3(
		0.0,
		height,
		distance
	)

	var desired_position := target.global_position + offset

	global_position = global_position.lerp(
		desired_position,
		1.0 - exp(-smoothness * delta)
	)

	look_at(
		target.global_position + Vector3(0, 0.4, 0),
		Vector3.UP
	)
