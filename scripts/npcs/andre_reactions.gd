extends Node
## Attach as a child of the imported Andre model. Call configure() with
## the player's head/camera and the drone node. No scene-tree searches per frame.

enum State { CONVERSATION, DRONE_POINT, DRONE_WATCH, PLAYER_ATTENTION }

const CONVERSATION := &"Andre_Standing_Conversation_40s"
const POINT := &"Andre_Drone_Point"
const ATTENTION := &"Andre_Player_Attention"
const IDLE := &"Andre_Idle_Beer_40s"
const BLEND_TIME := 0.32
const CHECK_INTERVAL := 0.18

@export var player_enter_distance: float = 4.0
@export var player_exit_distance: float = 5.0
@export var drone_enter_distance: float = 12.0
@export var drone_exit_distance: float = 15.0
@export var view_half_angle: float = 80.0
@export var minimum_drone_height: float = 0.8

var attention_clip: StringName = ATTENTION
var state: State = State.CONVERSATION
var player_target: Node3D
var drone_target: Node3D
var model: Node3D
var animation_player: AnimationPlayer
var skeleton: Skeleton3D
var look_modifier: LookAtModifier3D
var sensor_timer: Timer
var look_tween: Tween
var tracked_target: Node3D
var drone_latched := false

func configure(player_head: Node3D, drone: Node3D) -> void:
	player_target = player_head
	drone_target = drone

func _ready() -> void:
	model = get_parent() as Node3D
	if model == null:
		push_error("[Andre] Parent must be the imported model.")
		return
	animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if animation_player == null or skeletons.is_empty():
		push_error("[Andre] Missing animation player or skeleton.")
		return
	skeleton = skeletons[0] as Skeleton3D
	if not animation_player.has_animation(attention_clip) and animation_player.has_animation(&"Andre_Player_Attention_Loop"):
		attention_clip = &"Andre_Player_Attention_Loop"
	for clip in [CONVERSATION, POINT, attention_clip, IDLE]:
		if not animation_player.has_animation(clip):
			push_error("[Andre] Missing animation: " + String(clip))
			return
	if skeleton.find_bone("head") < 0:
		push_error("[Andre] Head bone unavailable.")
		return
	for clip in [CONVERSATION, attention_clip, IDLE]:
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation_player.get_animation(POINT).loop_mode = Animation.LOOP_NONE
	animation_player.animation_finished.connect(on_animation_finished)

	look_modifier = LookAtModifier3D.new()
	look_modifier.name = "AndreHeadTracking"
	look_modifier.bone_name = &"head"
	# The imported Andre asset faces +Z. The head bone has the same axis.
	look_modifier.forward_axis = LookAtModifier3D.BONE_AXIS_PLUS_Z
	look_modifier.primary_rotation_axis = Vector3.AXIS_Y
	look_modifier.use_angle_limitation = true
	look_modifier.primary_limit_angle = deg_to_rad(75.0)
	look_modifier.secondary_limit_angle = deg_to_rad(55.0)
	look_modifier.primary_damp_threshold = 0.85
	look_modifier.secondary_damp_threshold = 0.85
	look_modifier.influence = 0.0
	look_modifier.active = false
	skeleton.add_child(look_modifier)

	sensor_timer = Timer.new()
	sensor_timer.name = "ReactionSensor"
	sensor_timer.wait_time = CHECK_INTERVAL
	sensor_timer.timeout.connect(evaluate_targets)
	add_child(sensor_timer)
	sensor_timer.start()
	animation_player.play(CONVERSATION)

func target_visible(target: Node3D, radius: float, is_drone: bool) -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.is_visible_in_tree():
		return false
	if is_drone and target.has_method("is_stored") and bool(target.call("is_stored")):
		return false
	var offset := target.global_position - model.global_position
	if offset.length_squared() > radius * radius:
		return false
	if is_drone and offset.y < minimum_drone_height:
		return false
	# Keep the head within a natural forward field (no 180-degree twists).
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	if horizontal.length_squared() < 0.001:
		return true
	var forward := model.global_basis.z
	forward.y = 0.0
	return forward.normalized().dot(horizontal.normalized()) >= cos(deg_to_rad(view_half_angle))

func evaluate_targets() -> void:
	var player_radius := player_exit_distance if state == State.PLAYER_ATTENTION else player_enter_distance
	var drone_radius := drone_exit_distance if drone_latched else drone_enter_distance
	var drone_near := target_visible(drone_target, drone_radius, true)
	if not drone_near:
		drone_latched = false
	if target_visible(player_target, player_radius, false):
		change_state(State.PLAYER_ATTENTION, player_target)
	elif drone_near:
		if not drone_latched:
			drone_latched = true
			change_state(State.DRONE_POINT, drone_target)
		elif state != State.DRONE_POINT:
			change_state(State.DRONE_WATCH, drone_target)
	else:
		change_state(State.CONVERSATION, null)

func on_animation_finished(clip: StringName) -> void:
	if clip == POINT and state == State.DRONE_POINT:
		change_state(State.DRONE_WATCH, drone_target)
		evaluate_targets()

func change_state(next_state: State, target: Node3D) -> void:
	if next_state == state:
		if target != tracked_target:
			track_target(target)
		return
	state = next_state
	match state:
		State.CONVERSATION:
			animation_player.play(CONVERSATION, BLEND_TIME)
		State.DRONE_POINT:
			animation_player.play(POINT, BLEND_TIME)
		State.DRONE_WATCH, State.PLAYER_ATTENTION:
			animation_player.play(attention_clip, BLEND_TIME)
	track_target(target)

func track_target(target: Node3D) -> void:
	if target == tracked_target:
		return
	tracked_target = target
	if look_tween != null and look_tween.is_valid():
		look_tween.kill()
	if is_instance_valid(target):
		look_modifier.active = true
		look_modifier.target_node = look_modifier.get_path_to(target)
		look_modifier.duration = BLEND_TIME
		look_tween = create_tween()
		look_tween.tween_property(look_modifier, "influence", 1.0, BLEND_TIME)
	else:
		look_tween = create_tween()
		look_tween.tween_property(look_modifier, "influence", 0.0, BLEND_TIME)
		look_tween.tween_callback(disable_tracking)

func disable_tracking() -> void:
	look_modifier.active = false
	look_modifier.target_node = NodePath("")
