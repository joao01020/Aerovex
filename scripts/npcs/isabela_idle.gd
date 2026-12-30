extends Node3D

@export var pause_distance: float = 30.0
@export var resume_distance: float = 26.0
@export var optimize_by_distance: bool = true

const IDLE_ANIMATION: StringName = &"Isabela_Idle"

var animation_player: AnimationPlayer
var distance_timer: Timer

func _ready() -> void:
	animation_player = find_child(
		"AnimationPlayer", true, false
	) as AnimationPlayer

	if animation_player == null:
		push_warning("[Isabela] AnimationPlayer not found")
		return

	if not animation_player.has_animation(IDLE_ANIMATION):
		push_warning("[Isabela] Idle animation not found")
		print(animation_player.get_animation_list())
		return

	var animation := animation_player.get_animation(IDLE_ANIMATION)
	animation.loop_mode = Animation.LOOP_LINEAR

	animation_player.play(IDLE_ANIMATION)

	if optimize_by_distance:
		distance_timer = Timer.new()
		distance_timer.wait_time = 0.5
		distance_timer.timeout.connect(_update_distance)
		add_child(distance_timer)
		distance_timer.start()

	print("[Isabela] Idle started")

func _update_distance() -> void:
	var camera := get_viewport().get_camera_3d()

	if camera == null:
		return

	var distance_squared := global_position.distance_squared_to(
		camera.global_position
	)

	if distance_squared > pause_distance * pause_distance:
		if animation_player.is_playing():
			animation_player.pause()

	elif distance_squared < resume_distance * resume_distance:
		if not animation_player.is_playing():
			animation_player.play(IDLE_ANIMATION)
