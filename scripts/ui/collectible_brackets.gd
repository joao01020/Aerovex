extends Sprite3D
## Shared, depth-tested marker for a small collectible. No light or particles.
const SHOW_DISTANCE := 5.0
const HEIGHT := 0.055
const PULSE_LOW := 0.58
const TEXTURE_SIZE := 96
static var _shared_texture: Texture2D

var pickup: Node3D
var poll: Timer
var pulse: Tween

func configure(target: Node3D) -> void:
    pickup = target
    hide()
    top_level = true
    texture = _get_texture()
    pixel_size = 0.0022
    billboard = BaseMaterial3D.BILLBOARD_ENABLED
    shaded = false
    no_depth_test = false
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    global_transform = Transform3D(Basis.IDENTITY, pickup.global_position + Vector3.UP * HEIGHT)
    if pickup.has_signal("collected"):
        pickup.connect("collected", _on_collected, CONNECT_ONE_SHOT)
    poll = Timer.new()
    poll.wait_time = 0.20
    poll.timeout.connect(_refresh)
    add_child(poll)
    poll.start()
    _refresh()

func _refresh() -> void:
    if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
        _on_collected()
        return
    var camera := get_viewport().get_camera_3d()
    var near := is_instance_valid(camera) and camera.name == "PlayerCamera" and pickup.is_visible_in_tree()
    if near:
        near = camera.global_position.distance_squared_to(pickup.global_position) <= SHOW_DISTANCE * SHOW_DISTANCE
    if near and pickup.has_method("can_interact"):
        near = bool(pickup.call("can_interact"))
    if not near:
        _deactivate()
        return
    global_position = pickup.global_position + Vector3.UP * HEIGHT
    if visible:
        return
    show()
    modulate.a = 1.0
    pulse = create_tween().set_loops()
    pulse.tween_property(self, "modulate:a", PULSE_LOW, 0.9).set_trans(Tween.TRANS_SINE)
    pulse.tween_property(self, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)

func _deactivate() -> void:
    hide()
    if pulse != null and pulse.is_valid():
        pulse.kill()
    pulse = null

func _on_collected(_item_id: Variant = null) -> void:
    _deactivate()
    if is_instance_valid(poll):
        poll.stop()
    queue_free()

static func _get_texture() -> Texture2D:
    if _shared_texture != null:
        return _shared_texture
    var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
    var segments := [
        [Vector2(17, 37), Vector2(17, 17)], [Vector2(17, 17), Vector2(37, 17)],
        [Vector2(59, 17), Vector2(79, 17)], [Vector2(79, 17), Vector2(79, 37)],
        [Vector2(17, 59), Vector2(17, 79)], [Vector2(17, 79), Vector2(37, 79)],
        [Vector2(59, 79), Vector2(79, 79)], [Vector2(79, 79), Vector2(79, 59)]
    ]
    # A soft glow baked into alpha. Works in Compatibility without Glow.
    var mint := Color("#7fffd0")
    for y in range(TEXTURE_SIZE):
        for x in range(TEXTURE_SIZE):
            var point := Vector2(x, y)
            var distance := 100.0
            for segment in segments:
                var nearest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
                distance = minf(distance, point.distance_to(nearest))
            var halo := 0.25 * (1.0 - smoothstep(1.4, 7.0, distance))
            var core := 1.0 - smoothstep(1.5, 2.6, distance)
            var alpha := maxf(core, halo)
            image.set_pixel(x, y, Color(mint.r, mint.g, mint.b, alpha))
    _shared_texture = ImageTexture.create_from_image(image)
    return _shared_texture
