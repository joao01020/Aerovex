extends Node

signal camera_changed(fpv: bool)

@export var third_person_camera: Camera3D
@export var fpv_camera: Camera3D

var fpv_enabled: bool = false

func _ready() -> void:
	if is_instance_valid(third_person_camera):
		third_person_camera.make_current()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.physical_keycode == KEY_C:
				switch_camera()
				get_viewport().set_input_as_handled()

func switch_camera() -> void:
	if not is_instance_valid(third_person_camera):
		return

	if not is_instance_valid(fpv_camera):
		return

	fpv_enabled = not fpv_enabled

	if fpv_enabled:
		fpv_camera.make_current()
		print("Camera: FPV")
	else:
		third_person_camera.make_current()
		print("Camera: Third Person")

	camera_changed.emit(fpv_enabled)
