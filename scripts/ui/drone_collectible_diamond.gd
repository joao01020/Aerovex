extends "res://scripts/ui/collectible_brackets.gd"
## Reuses the collectible marker lifecycle, but never frees on drone storage.
const DRONE_DISTANCE := 8.0
const DRONE_HEIGHT := 0.30
const BOB_PIXELS := 9.0
static var _diamond_texture: Texture2D

func configure_drone(target: Node3D) -> void:
    pickup = target
    hide()
    top_level = true
    texture = _get_diamond_texture()
    pixel_size = 0.0031
    billboard = BaseMaterial3D.BILLBOARD_ENABLED
    shaded = false
    no_depth_test = false
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    global_transform = Transform3D(Basis.IDENTITY, pickup.global_position + Vector3.UP * DRONE_HEIGHT)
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
        near = camera.global_position.distance_squared_to(pickup.global_position) <= DRONE_DISTANCE * DRONE_DISTANCE
    if near:
        near = not bool(pickup.call("is_stored")) and bool(pickup.call("can_be_collected"))
    if not near:
        _deactivate()
        return

    global_position = pickup.global_position + Vector3.UP * DRONE_HEIGHT
    if visible:
        return

    show()
    modulate.a = 1.0
    offset = Vector2.ZERO
    pulse = create_tween().set_loops()
    pulse.tween_property(self, "modulate:a", PULSE_LOW, 0.9).set_trans(Tween.TRANS_SINE)
    pulse.parallel().tween_property(self, "offset:y", -BOB_PIXELS, 0.9).set_trans(Tween.TRANS_SINE)
    pulse.chain().tween_property(self, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
    pulse.parallel().tween_property(self, "offset:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE)

static func _get_diamond_texture() -> Texture2D:
    if _diamond_texture != null:
        return _diamond_texture
    var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
    var mint := Color("#7fffd0")
    var center := float(TEXTURE_SIZE - 1) * 0.5
    for y in range(TEXTURE_SIZE):
        for x in range(TEXTURE_SIZE):
            var radius := absf(float(x) - center) + absf(float(y) - center)
            var core := 1.0 - smoothstep(24.0, 26.0, radius)
            var halo := 0.29 * (1.0 - smoothstep(24.0, 37.0, radius))
            image.set_pixel(x, y, Color(mint.r, mint.g, mint.b, maxf(core, halo)))
    _diamond_texture = ImageTexture.create_from_image(image)
    return _diamond_texture
