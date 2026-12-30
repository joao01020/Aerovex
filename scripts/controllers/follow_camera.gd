extends Camera3D

@export var target: Node3D
@export var distance: float = 5.5
@export var height: float = 2.0
@export var smoothness: float = 9.0

func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

    if is_instance_valid(target):
        target.get_global_transform_interpolated()


func _process(delta: float) -> void:
    if not is_current():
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

    var desired_position := pose.origin + offset

    global_position = global_position.lerp(
        desired_position,
        1.0 - exp(-smoothness * delta)
    )

    var look_target := pose.origin + Vector3(0, 0.4, 0)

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
