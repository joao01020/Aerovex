extends Camera3D

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

@export var target: Node3D
@export var distance: float = 2.2
@export var height: float = 0.8
@export var smoothness: float = 9.0

var smoothed_offset := Vector3.ZERO
var offset_initialized := false

func _ready() -> void:
    if AerovexFeatures.enabled("camera-distance-culling"):
        far = 600.0

    print("[CameraCulling] Third-person far: ", far)

    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

    if is_instance_valid(target):
        target.get_global_transform_interpolated()


func _process(delta: float) -> void:
    if not is_current():
        offset_initialized = false
        return

    if not is_instance_valid(target):
        return

    var pose := target.get_global_transform_interpolated()

    if target is RigidBody3D:
        if target.sleeping:
            pose = target.global_transform

    var forward := -pose.basis.z
    forward.y = 0.0

    if forward.length_squared() < 0.001:
        forward = -global_transform.basis.z
        forward.y = 0.0

    forward = forward.normalized()
    var yaw := atan2(-forward.x, -forward.z)
    var heading := Basis(Vector3.UP, yaw)

    var offset := heading * Vector3(
        0.0,
        height,
        distance
    )

    if not offset_initialized:
        smoothed_offset = offset
        offset_initialized = true
    else:
        smoothed_offset = smoothed_offset.lerp(
            offset,
            1.0 - exp(-smoothness * delta)
        )

    global_position = pose.origin + smoothed_offset

    var look_target := pose.origin + Vector3(0, 0.12, 0)

    if global_position.distance_squared_to(look_target) > 0.0001:
        look_at(look_target, Vector3.UP)

    apply_crash_shake()


func apply_crash_shake() -> void:
    if not is_instance_valid(target):
        return

    if not target.has_method("get_camera_shake"):
        return

    var strength: float = target.call(
        "get_camera_shake"
    )

    h_offset = randf_range(
        -0.12, 0.12
    ) * strength

    v_offset = randf_range(
        -0.12, 0.12
    ) * strength
