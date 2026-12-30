extends SkeletonModifier3D
## Procedural jaw gesture over the existing body clips, not phoneme lip sync.
var jaw_id: int = -1
var speaking := false
var phase := 0.0
var amount := 0.0
var neutral := Quaternion.IDENTITY
var rng := RandomNumberGenerator.new()
var rate := 1.0

func setup(skeleton: Skeleton3D, bone_id: int) -> void:
	jaw_id = bone_id
	neutral = skeleton.get_bone_rest(jaw_id).basis.orthonormalized().get_rotation_quaternion()
	rng.randomize()
	rate = rng.randf_range(0.85, 1.2)
	phase = rng.randf_range(0.0, 6.28)

func set_voice(value: bool) -> void:
	if value and not speaking:
		rate = rng.randf_range(0.85, 1.2)
	speaking = value

func _process_modification() -> void:
	var sk := get_skeleton()
	if jaw_id < 0 or not is_instance_valid(sk):
		return
	var dt := clampf(get_process_delta_time(), 0.001, 0.1)
	phase += dt * rate
	var goal := 0.0
	if speaking:
		goal = deg_to_rad(clampf(2.8 + sin(phase * 15.7) * 2.2 + sin(phase * 9.1) * 1.7, 0.0, 7.0))
	amount = lerpf(amount, goal, 1.0 - exp(-13.0 * dt))
	var parent := sk.get_bone_parent(jaw_id)
	var parent_q := Quaternion.IDENTITY
	if parent >= 0:
		parent_q = sk.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var local_axis := parent_q.inverse() * Vector3.RIGHT
	# Replace only the jaw rotation; the original gestures, arms and props stay intact.
	sk.set_bone_pose_rotation(jaw_id, (Quaternion(local_axis.normalized(), amount) * neutral).normalized())
