extends RefCounted

# Conservative visibility: a bounding sphere must be outside the active
# camera frustum. A wall is not treated as proof of occlusion.
# The player's physical body is checked separately from the drone camera.
static func can_change(
    owner: Node3D,
    position: Vector3,
    min_distance: float,
    center_offset: float,
    radius: float
) -> bool:
    if not is_instance_valid(owner) or not owner.is_inside_tree():
        return false

    var world := owner.get_parent()
    if world == null:
        return false

    var body := world.get_node_or_null("Player") as Node3D
    var camera := owner.get_viewport().get_camera_3d()

    # Fail closed if the world or active camera is not fully initialized.
    if not is_instance_valid(body) or not is_instance_valid(camera):
        return false

    if body.global_position.distance_to(position) < min_distance:
        return false
    if camera.global_position.distance_to(position) < min_distance:
        return false

    var center := position + Vector3.UP * center_offset
    return outside_camera(camera, center, radius)


static func outside_camera(
    camera: Camera3D,
    center: Vector3,
    radius: float
) -> bool:
    for plane in camera.get_frustum():
        if plane.distance_to(center) > radius:
            return true
    return false
