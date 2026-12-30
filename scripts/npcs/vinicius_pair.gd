extends Node
## One timer for both actors; animation curves remain the source of movement.
enum State { CONVERSATION, PLAYER, DRONE_POINT, DRONE_WATCH }
const TALK := &"Vinicius_Conversation_40s"
const LOOK := &"Vinicius_Drone_Look"
const ATTENTION := &"Vinicius_Player_Attention"
const INTERVAL := 0.2
const RETURN_DELAY := 2.0
const BLEND := 0.32
const PERIOD := 40.0
const ACTIVE_RADIUS := 45.0
const SLEEP_RADIUS := 55.0

var andre: Node3D
var vinicius: Node3D
var andre_controller: Node
var andre_anim: AnimationPlayer
var vin_anim: AnimationPlayer
var vin_head: LookAtModifier3D
var player_target: Node3D
var drone_target: Node3D
var timer: Timer
var attention_clip: StringName
var look_tween: Tween
var state: State = State.CONVERSATION
var phase: float = 0.0
var quiet_time: float = 0.0
var sleeping := false
var drone_latched := false
var pulse_group: Node
var group_player_time := 0.0
var group_drone_time := 0.0
const PulseGroup = preload("res://scripts/npcs/group_conversation.gd")

func configure(a: Node3D, v: Node3D, controller: Node) -> bool:
	andre = a
	vinicius = v
	andre_controller = controller
	andre_anim = controller.get("animation_player") as AnimationPlayer
	player_target = controller.get("player_target") as Node3D
	drone_target = controller.get("drone_target") as Node3D
	vin_anim = v.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skels := v.find_children("*", "Skeleton3D", true, false)
	if not is_instance_valid(andre_anim) or not is_instance_valid(vin_anim) or skels.is_empty():
		return false
	if not is_instance_valid(player_target) or not is_instance_valid(drone_target):
		return false
	if not andre_anim.has_animation(&"Andre_Standing_Conversation_40s") or not andre_anim.has_animation(&"Andre_Drone_Point"):
		return false
	attention_clip = ATTENTION if vin_anim.has_animation(ATTENTION) else &"Vinicius_Player_Attention_Loop"
	for clip in [TALK, LOOK, attention_clip]:
		if not vin_anim.has_animation(clip):
			return false
	if absf(vin_anim.get_animation(TALK).length - PERIOD) > 0.05 or absf(andre_anim.get_animation(&"Andre_Standing_Conversation_40s").length - PERIOD) > 0.05:
		return false
	var skeleton := skels[0] as Skeleton3D
	if skeleton.find_bone("head") < 0 or not controller.has_method("change_state") or not controller.has_method("track_target"):
		return false
	var sensor := controller.get("sensor_timer") as Timer
	if not is_instance_valid(sensor):
		return false
	vin_head = LookAtModifier3D.new()
	vin_head.name = "ViniciusHeadTracking"
	vin_head.bone_name = &"head"
	vin_head.forward_axis = LookAtModifier3D.BONE_AXIS_PLUS_Z
	vin_head.primary_rotation_axis = Vector3.AXIS_Y
	vin_head.use_angle_limitation = true
	vin_head.primary_limit_angle = deg_to_rad(70.0)
	vin_head.secondary_limit_angle = deg_to_rad(50.0)
	vin_head.primary_damp_threshold = 0.85
	vin_head.secondary_damp_threshold = 0.85
	vin_head.influence = 0.0
	vin_head.active = false
	skeleton.add_child(vin_head)
	vin_anim.get_animation(TALK).loop_mode = Animation.LOOP_LINEAR
	vin_anim.get_animation(attention_clip).loop_mode = Animation.LOOP_LINEAR
	vin_anim.get_animation(LOOK).loop_mode = Animation.LOOP_NONE
	# The pair is now the only owner of reactions. No duplicate Andre timer.
	sensor.stop()
	var old_callback := Callable(controller, "on_animation_finished")
	if andre_anim.animation_finished.is_connected(old_callback):
		andre_anim.animation_finished.disconnect(old_callback)
	andre_anim.animation_finished.connect(on_andre_finished)
	return true

func _ready() -> void:
	timer = Timer.new()
	timer.name = "PairSensor"
	timer.wait_time = INTERVAL
	timer.timeout.connect(evaluate)
	add_child(timer)
	start_conversation()
	pulse_group = PulseGroup.new()
	pulse_group.name = "PulseGroupConversation"
	pulse_group.call("configure", self)
	add_child(pulse_group)
	timer.start()
	evaluate()

func distance_squared(target: Node3D) -> float:
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.is_visible_in_tree():
		return INF
	return minf(andre.global_position.distance_squared_to(target.global_position), vinicius.global_position.distance_squared_to(target.global_position))

func drone_available() -> bool:
	return is_instance_valid(drone_target) and (not drone_target.has_method("is_stored") or not bool(drone_target.call("is_stored")))

func drone_in_view(radius: float) -> bool:
	if not drone_available() or distance_squared(drone_target) > radius * radius:
		return false
	# A flying drone in front of either person can interrupt both.
	for npc in [andre, vinicius]:
		var offset: Vector3 = drone_target.global_position - npc.global_position
		if offset.y < 0.8 or offset.length_squared() > radius * radius:
			continue
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		if horizontal.length_squared() < 0.001:
			return true
		var forward: Vector3 = npc.global_basis.z
		forward.y = 0.0
		if forward.normalized().dot(horizontal.normalized()) >= cos(deg_to_rad(85.0)):
			return true
	return false

func evaluate() -> void:
	_evaluate_pair()
	if is_instance_valid(pulse_group):
		pulse_group.call("tick", INTERVAL)

func _evaluate_pair() -> void:
	var player_distance := distance_squared(player_target)
	var drone_distance := distance_squared(drone_target) if drone_available() else INF
	var active_limit := ACTIVE_RADIUS if sleeping else SLEEP_RADIUS
	if minf(player_distance, drone_distance) > active_limit * active_limit:
		if not sleeping:
			sleep_pair()
		return
	if sleeping:
		sleeping = false
		start_conversation()
	var p_radius := 4.0 if state == State.PLAYER else 3.0
	var d_radius := 15.0 if drone_latched else 12.0
	var drone_near := drone_in_view(d_radius)
	if not drone_near:
		drone_latched = false
	# Give a passing player/drone attention, then continue the social group.
	# Reset the latch once the visitor leaves; standalone pair stays unchanged.
	var group_ready := is_instance_valid(pulse_group) and bool(pulse_group.get("ready_group"))
	if group_ready:
		if player_distance > 16.0:
			group_player_time = 0.0
		elif player_distance <= p_radius * p_radius:
			group_player_time += INTERVAL
		if not drone_near:
			group_drone_time = 0.0
		else:
			group_drone_time += INTERVAL
	if player_distance <= p_radius * p_radius and (not group_ready or group_player_time < 5.0):
		quiet_time = 0.0
		set_reaction(State.PLAYER, player_target)
	elif drone_near and (not group_ready or group_drone_time < 8.0):
		quiet_time = 0.0
		if not drone_latched:
			drone_latched = true
			set_reaction(State.DRONE_POINT, drone_target)
		elif state != State.DRONE_POINT:
			set_reaction(State.DRONE_WATCH, drone_target)
	elif state != State.CONVERSATION:
		quiet_time += INTERVAL
		if quiet_time + 0.0001 >= RETURN_DELAY:
			start_conversation()
	else:
		# Normally clocks advance together. Correct only meaningful drift.
		var delta := absf(andre_anim.current_animation_position - vin_anim.current_animation_position)
		if minf(delta, PERIOD - delta) > 0.10:
			vin_anim.seek(andre_anim.current_animation_position, true)

func capture_phase() -> void:
	if state == State.CONVERSATION and andre_anim.is_playing():
		phase = fposmod(andre_anim.current_animation_position, PERIOD)

func start_conversation() -> void:
	state = State.CONVERSATION
	quiet_time = 0.0
	andre_controller.call("change_state", 0, null)
	andre_anim.play(&"Andre_Standing_Conversation_40s", BLEND)
	vin_anim.play(TALK, BLEND)
	andre_anim.seek(phase, false)
	vin_anim.seek(phase, false)
	track(null)

func set_reaction(next: State, target: Node3D) -> void:
	if state == next:
		return
	capture_phase()
	state = next
	match state:
		State.PLAYER:
			andre_controller.call("change_state", 3, target)
			vin_anim.play(attention_clip, BLEND)
		State.DRONE_POINT:
			andre_controller.call("change_state", 1, target)
			vin_anim.play(LOOK, BLEND)
		State.DRONE_WATCH:
			andre_controller.call("change_state", 2, target)
			vin_anim.play(attention_clip, BLEND)
	track(target)

func on_andre_finished(clip: StringName) -> void:
	if clip == &"Andre_Drone_Point" and state == State.DRONE_POINT and not sleeping:
		set_reaction(State.DRONE_WATCH, drone_target)

func track(target: Node3D) -> void:
	if look_tween != null and look_tween.is_valid():
		look_tween.kill()
	if is_instance_valid(target):
		vin_head.active = true
		vin_head.target_node = vin_head.get_path_to(target)
		vin_head.duration = BLEND
		look_tween = create_tween()
		look_tween.tween_property(vin_head, "influence", 1.0, BLEND)
	else:
		look_tween = create_tween()
		look_tween.tween_property(vin_head, "influence", 0.0, BLEND)
		look_tween.tween_callback(disable_look)

func disable_look() -> void:
	vin_head.active = false
	vin_head.target_node = NodePath("")

func sleep_pair() -> void:
	capture_phase()
	sleeping = true
	drone_latched = false
	andre_anim.pause()
	vin_anim.pause()
	if look_tween != null and look_tween.is_valid():
		look_tween.kill()
	disable_look()
	vin_head.influence = 0.0
	andre_controller.call("track_target", null)
	# Existing Andre tween fades the tracking and disables the modifier.
