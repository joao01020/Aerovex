extends SkeletonModifier3D
# Applies after the animation mixer. Inactive whenever no player is nearby.

var target: Node3D
var npc: Node3D
var player_animation: AnimationPlayer
var head_index := -1
var forward_sign := 1.0
var neutral_forward_local := Vector3.ZERO
const LIMIT := deg_to_rad(35.0)

func _process_modification() -> void:
    var skeleton := get_skeleton()
    if skeleton == null or head_index < 0 or not is_instance_valid(target) or not is_instance_valid(npc):
        return
    var pose := skeleton.get_bone_global_pose(head_index)
    var up := (skeleton.global_basis.inverse() * npc.global_basis.y).normalized()
    var base_forward := (skeleton.global_basis.inverse() * npc.global_basis.z * forward_sign).normalized()
    var facing := (pose.basis * neutral_forward_local).normalized()
    var target_position := target.global_position + Vector3.UP * 1.45
    var direction := skeleton.to_local(target_position) - pose.origin
    base_forward = (base_forward - up * base_forward.dot(up)).normalized()
    facing = (facing - up * facing.dot(up)).normalized()
    direction = (direction - up * direction.dot(up)).normalized()
    if facing.is_zero_approx() or direction.is_zero_approx():
        return
    var desired_yaw := clampf(base_forward.signed_angle_to(direction, up), -LIMIT, LIMIT)
    var current_yaw := base_forward.signed_angle_to(facing, up)
    var correction := clampf(wrapf(desired_yaw - current_yaw, -PI, PI), -LIMIT, LIMIT)
    # Give the baked radio gesture priority; smoothly fade gaze around it.
    var gate := 1.0
    if is_instance_valid(player_animation):
        var t := player_animation.current_animation_position
        gate = 1.0 - smoothstep(15.0, 16.5, t) * (1.0 - smoothstep(24.0, 26.0, t))
    pose.basis = Basis(up, correction * gate) * pose.basis
    skeleton.set_bone_global_pose(head_index, pose)
