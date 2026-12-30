extends Node
## Distance-based animation LOD; only one 200 ms timer.
const CLIP := &"Isabela_Dance_40s"
const ACTIVE_RADIUS := 45.0
const SLEEP_RADIUS := 55.0
const INTERVAL := 0.2

var animation_player: AnimationPlayer
var actor: Node3D
var player_target: Node3D
var sleeping := false
var sensor_timer: Timer

func configure(npc: Node3D, player: Node3D, anim: AnimationPlayer) -> void:
	actor = npc
	player_target = player
	animation_player = anim

func _ready() -> void:
	animation_player.get_animation(CLIP).loop_mode = Animation.LOOP_LINEAR
	animation_player.play(CLIP)
	animation_player.advance(0.0)
	sensor_timer = Timer.new()
	sensor_timer.name = "DistanceTimer"
	sensor_timer.wait_time = INTERVAL
	sensor_timer.timeout.connect(evaluate_distance)
	add_child(sensor_timer)
	evaluate_distance()
	sensor_timer.start()

func evaluate_distance() -> void:
	if not is_instance_valid(actor) or not is_instance_valid(animation_player):
		return
	var distance_sq := INF
	if is_instance_valid(player_target) and player_target.is_inside_tree():
		distance_sq = actor.global_position.distance_squared_to(player_target.global_position)
	# The active FPV camera also counts, so the drone can see her dancing.
	var camera := actor.get_viewport().get_camera_3d()
	if is_instance_valid(camera):
		distance_sq = minf(distance_sq, actor.global_position.distance_squared_to(camera.global_position))
	if not sleeping and distance_sq > SLEEP_RADIUS * SLEEP_RADIUS:
		animation_player.pause()
		sleeping = true
	elif sleeping and distance_sq < ACTIVE_RADIUS * ACTIVE_RADIUS:
		# Resumes the same paused animation, retaining its playback position.
		animation_player.play(CLIP)
		sleeping = false
