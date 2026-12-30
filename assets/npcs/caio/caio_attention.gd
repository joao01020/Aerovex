extends SkeletonModifier3D
## Attach as a direct child of Caio's Skeleton3D.
## Player and drone should belong to the configured groups.

@export var animation_player: AnimationPlayer
@export var player_group: StringName = &"player"
@export var drone_group: StringName = &"drone"
@export var head_bone: StringName = &"head"
@export var jaw_bone: StringName = &"jaw"
@export var forward_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var notice_distance: float = 5.0
@export var yaw_limit: float = 48.0
@export var pitch_limit: float = 24.0
@export var player_eye_height: float = 1.5
@export var turn_speed: float = 5.0
@export var ambient_laugh_enabled: bool = true
@export var laugh_min_interval: float = 45.0
@export var laugh_max_interval: float = 100.0
var laugh_bones: Array[StringName] = [&"jaw"]
var _rng := RandomNumberGenerator.new()
var _laugh_countdown: float = -1.0
var _laugh_clip: Animation
var _laugh_time: float = 0.0
var _last_laugh: StringName
var _laugh_tracks: Array[Dictionary] = []
var _target: Node3D
var group_controlled := false
var group_target: Node3D
var _check_time: float = 0.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _speech_time: float = 0.0
var _speaking: bool = false
var _jaw_amount: float = 0.0

func _ready() -> void:
	_rng.randomize()
	_laugh_countdown = _rng.randf_range(laugh_min_interval, maxf(laugh_min_interval, laugh_max_interval))

func _can_laugh() -> bool:
	if _speaking or _drinking() or is_instance_valid(_laugh_clip):
		return false
	if is_instance_valid(animation_player) and String(animation_player.current_animation).contains("caio_life"):
		var t := animation_player.current_animation_position
		if t < 3.0 and t > 0.9:
			return false
	return true

func laugh_now() -> bool:
	if not _can_laugh() or not is_instance_valid(animation_player):
		return false
	var clips: Array[StringName] = []
	for name in animation_player.get_animation_list():
		if String(name).contains("laugh_soft") or String(name).contains("laugh_short"):
			clips.append(name)
	if clips.is_empty():
		return false
	if clips.size() > 1 and clips.has(_last_laugh):
		clips.erase(_last_laugh)
	_last_laugh = clips[_rng.randi_range(0, clips.size() - 1)]
	_laugh_clip = animation_player.get_animation(_last_laugh)
	_laugh_tracks.clear()
	var skeleton := get_skeleton()
	if not is_instance_valid(skeleton):
		_laugh_clip = null
		return false
	for i in _laugh_clip.get_track_count():
		var path := _laugh_clip.track_get_path(i)
		if path.get_subname_count() == 0:
			continue
		var bone_name := path.get_subname(0)
		if not laugh_bones.has(bone_name):
			continue
		var id := skeleton.find_bone(bone_name)
		if id >= 0:
			_laugh_tracks.append({"track": i, "bone": id})
	if _laugh_tracks.is_empty():
		_laugh_clip = null
		return false
	_laugh_time = 0.0
	_laugh_countdown = _rng.randf_range(laugh_min_interval, maxf(laugh_min_interval, laugh_max_interval))
	return true

func _update_laugh(skeleton: Skeleton3D, dt: float, drinking: bool) -> void:
	if _speaking or drinking:
		_laugh_clip = null
	if ambient_laugh_enabled and not is_instance_valid(_laugh_clip):
		_laugh_countdown -= dt
		if _laugh_countdown <= 0.0:
			if not laugh_now():
				_laugh_countdown = _rng.randf_range(6.0, 12.0)
	if not is_instance_valid(_laugh_clip):
		return
	_laugh_time = minf(_laugh_time + dt, _laugh_clip.length)
	var fade := minf(clampf(_laugh_time / 0.10, 0.0, 1.0), clampf((_laugh_clip.length - _laugh_time) / 0.12, 0.0, 1.0))
	# Only the jaw and verified smile bones are overridden; never the body.
	for entry in _laugh_tracks:
		var track: int = entry["track"]
		var bone: int = entry["bone"]
		match _laugh_clip.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				var p := _laugh_clip.position_track_interpolate(track, _laugh_time)
				skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(p, fade))
			Animation.TYPE_ROTATION_3D:
				var q := _laugh_clip.rotation_track_interpolate(track, _laugh_time)
				skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(q, fade))
	if _laugh_time >= _laugh_clip.length:
		_laugh_clip = null

func set_speaking(value: bool) -> void:
	_speaking = value
	if value:
		_speech_time = 0.0

func _drinking() -> bool:
	if not is_instance_valid(animation_player) or not animation_player.is_playing():
		return false
	var clip := String(animation_player.current_animation).to_lower()
	if clip.contains("caio_life") or clip.contains("caio_drink"):
		var t := animation_player.current_animation_position
		return t >= 3.0 and t <= 8.0
	return clip.contains("drink_beer")

func _find_target(skeleton: Skeleton3D, head_at: Vector3, forward: Vector3) -> void:
	_target = null
	var best := notice_distance
	for group in [player_group, drone_group]:
		for node in get_tree().get_nodes_in_group(group):
			if not node is Node3D or not is_instance_valid(node):
				continue
			var candidate := node as Node3D
			var p := candidate.global_position
			if group == player_group:
				p.y += player_eye_height
			var delta := skeleton.to_local(p) - head_at
			var distance := delta.length()
			# Ignore objects behind the NPC. Avoid rotating the head 180 degrees.
			if distance < best and distance > 0.01 and delta.normalized().dot(forward) > -0.05:
				best = distance
				_target = candidate

func _rotate_bone(skeleton: Skeleton3D, id: int, rotation: Quaternion) -> void:
	if id < 0:
		return
	var parent := skeleton.get_bone_parent(id)
	var parent_rotation := Quaternion.IDENTITY
	if parent >= 0:
		parent_rotation = skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var local_delta := parent_rotation.inverse() * rotation * parent_rotation
	skeleton.set_bone_pose_rotation(id, (local_delta * skeleton.get_bone_pose_rotation(id)).normalized())

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if not is_instance_valid(skeleton):
		return
	var head_id := skeleton.find_bone(head_bone)
	if head_id < 0:
		return
	var dt := maxf(get_process_delta_time(), 0.001)
	var forward := forward_axis.normalized()
	if forward.length_squared() < 0.01:
		forward = Vector3.FORWARD
	var right := Vector3.UP.cross(forward).normalized()
	var head_at := skeleton.get_bone_global_pose(head_id).origin
	_check_time -= dt
	if _check_time <= 0.0:
		_check_time = 0.2
		if group_controlled:
			_target = group_target
		else:
			_find_target(skeleton, head_at, forward)
	var yaw_goal := 0.0
	var pitch_goal := 0.0
	var drinking := _drinking()
	if is_instance_valid(_target) and not drinking:
		var target_at := _target.global_position
		if _target.is_in_group(player_group):
			target_at.y += player_eye_height
		var direction := (skeleton.to_local(target_at) - head_at).normalized()
		yaw_goal = clampf(atan2(direction.dot(right), direction.dot(forward)), -deg_to_rad(yaw_limit), deg_to_rad(yaw_limit))
		pitch_goal = clampf(atan2(direction.y, Vector2(direction.x, direction.z).length()), -deg_to_rad(pitch_limit), deg_to_rad(pitch_limit))
	var blend := 1.0 - exp(-turn_speed * dt)
	_yaw = lerpf(_yaw, yaw_goal, blend)
	_pitch = lerpf(_pitch, pitch_goal, blend)
	var head_turn := Quaternion(Vector3.UP, _yaw) * Quaternion(right, -_pitch)
	_rotate_bone(skeleton, head_id, head_turn)
	# Optional procedural speech gesture. This is not phoneme-accurate lip sync.
	_speech_time += dt
	var mouth_goal := 0.0
	if _speaking and not drinking:
		mouth_goal = deg_to_rad(clampf(3.0 + sin(_speech_time * 17.0) * 3.0 + sin(_speech_time * 8.7) * 2.0, 0.0, 8.0))
	_jaw_amount = lerpf(_jaw_amount, mouth_goal, blend)
	_rotate_bone(skeleton, skeleton.find_bone(jaw_bone), Quaternion(right, _jaw_amount))
	_update_laugh(skeleton, dt, drinking)
