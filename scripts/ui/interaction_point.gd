extends "res://scripts/ui/collectible_brackets.gd"
## Persistent interaction hint, sharing the marker base without a per-object timer.
const MANAGER_GROUP := "aerovex_interaction_point_manager"
const POINT_DISTANCE := 3.0
const POINT_LOW := 0.52
static var _point_texture: Texture2D
static var _bed_texture: Texture2D

const BED_DISTANCE := 4.0
const BED_FLOAT_HEIGHT := 0.12

var point_kind := ""
var bed_float_offset := 0.0

var local_anchor := Vector3.ZERO
var suppressed_until := 0
var door_face_offset := Vector3.ZERO
# Extended interaction points V2

class PointManager extends Node:
    var markers: Array[Node] = []
    var timer: Timer
    var desktop: Node
    var sleep_service: Node

    func _ready() -> void:
        add_to_group("aerovex_interaction_point_manager")
        timer = Timer.new()
        timer.wait_time = 0.20
        timer.timeout.connect(_tick)
        add_child(timer)

    func register(marker: Node) -> void:
        if not markers.has(marker):
            markers.append(marker)
        if timer.is_stopped():
            timer.start()
        # Register one object without rescanning every existing marker.
        marker.call("_refresh_point", get_viewport().get_camera_3d(), _context_blocked())

    func _context_blocked() -> bool:
        if not is_instance_valid(desktop):
            desktop = get_tree().get_first_node_in_group("computer_desktop")
        if not is_instance_valid(sleep_service):
            sleep_service = get_tree().get_first_node_in_group("sleep_service")
        return (is_instance_valid(desktop) and bool(desktop.get("desktop_open"))) or (is_instance_valid(sleep_service) and bool(sleep_service.get("sleeping")))

    func _tick() -> void:
        var blocked := _context_blocked()
        var camera := get_viewport().get_camera_3d()
        for i in range(markers.size() - 1, -1, -1):
            var marker := markers[i]
            if not is_instance_valid(marker) or marker.is_queued_for_deletion():
                markers.remove_at(i)
                continue
            marker.call("_refresh_point", camera, blocked)
        if markers.is_empty():
            timer.stop()

func configure_point(target: Node3D, kind: String) -> void:
    pickup = target
    hide()
    top_level = true
    point_kind = kind

    if point_kind == "bed":
        texture = _get_bed_texture()
        pixel_size = 0.0035
    else:
        texture = _get_point_texture()
        pixel_size = 0.0017
    billboard = BaseMaterial3D.BILLBOARD_ENABLED
    shaded = false
    no_depth_test = false
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    local_anchor = _find_anchor(kind)
    global_transform = Transform3D(Basis.IDENTITY, pickup.to_global(local_anchor))
    var manager = get_tree().get_first_node_in_group(MANAGER_GROUP)
    if not is_instance_valid(manager):
        manager = PointManager.new()
        manager.name = "InteractionPointManager"
        var owner_scene := get_tree().current_scene
        # Use the target's viewport in isolated scenes and tests.
        if not is_instance_valid(owner_scene) or owner_scene.get_viewport() != get_viewport():
            owner_scene = get_viewport()
        owner_scene.add_child(manager)
    manager.register(self)

func _find_anchor(kind: String) -> Vector3:
    var bounds := AABB()
    var found := false
    for node in pickup.find_children("*", "CollisionShape3D", true, false):
        var collider := node as CollisionShape3D
        if collider.disabled or collider.shape == null:
            continue
        var mesh := collider.shape.get_debug_mesh()
        if mesh == null:
            continue
        var box: AABB = collider.global_transform * mesh.get_aabb()
        if kind == "door":
            box = (pickup.global_transform.affine_inverse() * collider.global_transform) * mesh.get_aabb()
        if not found:
            bounds = box
            found = true
        else:
            bounds = bounds.merge(box)
    if not found:
        var fallback := 0.25 if kind == "computer" else (0.18 if kind == "bed" else 0.12)
        return pickup.to_local(pickup.global_position + Vector3.UP * fallback)
    if kind == "door":
        var center := bounds.get_center()
        center.y = bounds.position.y + bounds.size.y * 0.62
        # Put the point just outside the thinner horizontal face.
        if bounds.size.x < bounds.size.z:
            door_face_offset = Vector3.RIGHT * (bounds.size.x * 0.5 + 0.055)
        else:
            door_face_offset = Vector3.BACK * (bounds.size.z * 0.5 + 0.055)
        return center
    var top := bounds.get_center()
    top.y = bounds.end.y + (0.65 if kind == "bed" else 0.10)
    return pickup.to_local(top)

func _refresh_point(camera: Camera3D, blocked: bool) -> void:
    if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
        _on_collected()
        return
    var near := not blocked and is_instance_valid(camera) and camera.name == "PlayerCamera" and pickup.is_visible_in_tree()
    var world_anchor := Vector3.ZERO
    if near:
        world_anchor = pickup.to_global(local_anchor)
        var distance := (
            BED_DISTANCE if point_kind == "bed"
            else POINT_DISTANCE
        )

        near = (
            camera.global_position.distance_squared_to(world_anchor)
            <= distance * distance
        )
    if near and door_face_offset != Vector3.ZERO:
        var local_view := pickup.to_local(camera.global_position) - local_anchor
        var face := door_face_offset if local_view.dot(door_face_offset) >= 0.0 else -door_face_offset
        world_anchor = pickup.to_global(local_anchor + face)
    if near:
        near = Time.get_ticks_msec() >= suppressed_until and bool(pickup.call("can_interact"))
    if not near:
        _deactivate()
        return
    global_position = world_anchor

    if point_kind == "bed":
        global_position.y += bed_float_offset

    if visible:
        return

    show()
    modulate.a = 1.0

    pulse = create_tween().set_loops()

    if point_kind == "bed":
        bed_float_offset = 0.0

        pulse.tween_method(
            _animate_bed_marker,
            0.0,
            1.0,
            3.0
        ).set_trans(Tween.TRANS_LINEAR)

        return

    pulse.tween_property(self, "modulate:a", POINT_LOW, 1.25).set_trans(Tween.TRANS_SINE)
    pulse.tween_property(self, "modulate:a", 1.0, 1.25).set_trans(Tween.TRANS_SINE)

func suppress_for(seconds: float = 0.8) -> void:
    suppressed_until = Time.get_ticks_msec() + int(seconds * 1000.0)
    _deactivate()

static func _get_point_texture() -> Texture2D:
    if _point_texture != null:
        return _point_texture
    var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
    var blue := Color("#75c9ff")
    var pale := Color("#bfe9ff")
    var center := Vector2.ONE * float(TEXTURE_SIZE - 1) * 0.5
    for y in range(TEXTURE_SIZE):
        for x in range(TEXTURE_SIZE):
            var radius := Vector2(x, y).distance_to(center)
            var core := 1.0 - smoothstep(8.0, 10.0, radius)
            var halo := 0.29 * (1.0 - smoothstep(8.0, 35.0, radius))
            var color := blue.lerp(pale, core)
            color.a = maxf(core, halo)
            image.set_pixel(x, y, color)
    _point_texture = ImageTexture.create_from_image(image)
    return _point_texture


func _animate_bed_marker(progress: float) -> void:
    if not is_instance_valid(pickup):
        return

    bed_float_offset = (
        sin(progress * PI) * BED_FLOAT_HEIGHT
    )

    global_position = (
        pickup.to_global(local_anchor)
        + Vector3.UP * bed_float_offset
    )

    modulate.a = (
        0.65 + 0.35 * sin(progress * PI)
    )


static func _get_bed_texture() -> Texture2D:
    if _bed_texture != null:
        return _bed_texture

    _bed_texture = load(
        "res://assets/textures/ui/interactions/bed_sleep.svg"
    ) as Texture2D

    return _bed_texture
