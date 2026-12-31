extends Node3D
## Static NPC; no physics body, navigation or high-frequency perception scans.

@export var use_world_spawn: bool = false
@export var world_spawn: Vector3 = Vector3(1.914, 0.200, 42.977)
@export var facing_y_degrees: float = 0.0
@export var player_group: StringName = &"player"
@export var drone_group: StringName = &"drone"
@export var forward_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var wake_distance: float = 24.0
@export var sleep_distance: float = 30.0
@export var shadow_enabled: bool = false
@export var ambient_laugh_enabled: bool = true
@export var laugh_min_interval: float = 45.0
@export var laugh_max_interval: float = 100.0

const Attention = preload("res://assets/npcs/caio/caio_attention.gd")
var _animations: AnimationPlayer
var _attention: SkeletonModifier3D
var _loop: StringName
var _awake := true

func _ready() -> void:
	if use_world_spawn:
		global_position = world_spawn
		global_rotation.y = deg_to_rad(facing_y_degrees)
	var players := find_children("*", "AnimationPlayer", true, false)
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or skeletons.is_empty():
		push_warning("Caio: GLB sem AnimationPlayer ou Skeleton3D.")
		return
	_animations = players[0] as AnimationPlayer
	var skeleton := skeletons[0] as Skeleton3D
	for clip in _animations.get_animation_list():
		if String(clip).contains("caio_life"):
			_loop = clip
			break
	if _loop.is_empty():
		push_warning("Caio: animação caio_life_loop ausente.")
		return
	_animations.get_animation(_loop).loop_mode = Animation.LOOP_LINEAR
	_animations.play(_loop)
	_attention = Attention.new()
	_attention.name = "CaioAttention"
	_attention.animation_player = _animations
	_attention.player_group = player_group
	_attention.drone_group = drone_group
	_attention.forward_axis = forward_axis
	_attention.ambient_laugh_enabled = ambient_laugh_enabled
	_attention.laugh_min_interval = laugh_min_interval
	_attention.laugh_max_interval = laugh_max_interval
	var face_path := "res://assets/npcs/caio/npc_caio_face.json"
	if FileAccess.file_exists(face_path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(face_path))
		if data is Dictionary and data.has("laugh_bones"):
			var names: Array[StringName] = []
			for bone in data["laugh_bones"]:
				names.append(StringName(str(bone)))
			_attention.laugh_bones = names
	skeleton.add_child(_attention)
	if not shadow_enabled:
		for mesh in find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.timeout.connect(_update_distance)
	add_child(timer)
	timer.start()
	_update_distance()

func _update_distance() -> void:
	if not is_instance_valid(_animations):
		return
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var distance_sq := global_position.distance_squared_to(camera.global_position)
	if _awake and distance_sq > sleep_distance * sleep_distance:
		_awake = false
		_animations.pause()
		if is_instance_valid(_attention): _attention.active = false
	elif not _awake and distance_sq < wake_distance * wake_distance:
		_awake = true
		_animations.play(_loop)
		if is_instance_valid(_attention): _attention.active = true

func set_speaking(value: bool) -> void:
	if is_instance_valid(_attention):
		_attention.set_speaking(value)

func laugh_now() -> bool:
	if is_instance_valid(_attention) and _awake:
		return _attention.laugh_now()
	return false

# Viela group only. Standalone NPC behavior stays unchanged until enabled.
var _group_enabled := false
var _group_drink: StringName = &""

func enable_group_conversation() -> void:
	if _group_enabled or not is_instance_valid(_attention):
		return
	_group_enabled = true
	_attention.group_controlled = true
	_attention.ambient_laugh_enabled = false
	for clip in _animations.get_animation_list():
		if String(clip).contains("idle_beer_life"):
			_loop = clip
		if String(clip).contains("drink_beer_clean"):
			_group_drink = clip
	_animations.get_animation(_loop).loop_mode = Animation.LOOP_LINEAR
	if not _group_drink.is_empty():
		_animations.get_animation(_group_drink).loop_mode = Animation.LOOP_NONE
		_animations.animation_finished.connect(_group_finished)
	if _awake:
		_animations.play(_loop, 0.30)

func _group_finished(clip: StringName) -> void:
	if _group_enabled and _awake and clip == _group_drink:
		_animations.play(_loop, 0.35)

func set_group_gaze(target: Node3D) -> void:
	if is_instance_valid(_attention):
		_attention.group_target = target

func group_can_speak() -> bool:
	return _awake and is_instance_valid(_attention) and not _attention._drinking() and not is_instance_valid(_attention._laugh_clip)

func group_drink_now() -> bool:
	if not _group_enabled or _group_drink.is_empty() or not group_can_speak() or _attention._speaking:
		return false
	_animations.play(_group_drink, 0.35)
	return true

# Aerovex named NPC conversation V2
@onready var _named_conversation_setup: bool = _queue_named_conversation_bubble()

func _queue_named_conversation_bubble() -> bool:
	call_deferred("_install_named_conversation_bubble")
	return true

func _install_named_conversation_bubble() -> void:
	if not is_inside_tree() or has_node("ConversationBubble"):
		return
	var bubble := preload("res://scripts/ui/npc_conversation_marker.gd").new()
	bubble.name = "ConversationBubble"
	add_child(bubble)
	bubble.configure_npc(self)
