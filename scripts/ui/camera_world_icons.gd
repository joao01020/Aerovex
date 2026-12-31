extends Node3D
## Uses the existing surveillance snapshots. No _process, timer, or detection ray.
const MAX_ICONS := 24
const SCAN_RANGE := 28.0
const FORWARD_OFFSET := 0.40
const DOWN_OFFSET := 0.40
const CEILING_EXTRA := 0.25
const FALLBACK_DOWN := 0.55
const TEXTURE_SIZE := 96
const PIXEL_SIZE := 0.0052 # 80% of the original world size
const ACTIVE_TINT := Color("#ff7777")
const OFF_TINT := Color("#94a3b8")

var icon_texture: Texture2D
var pool: Array[Sprite3D] = []
var visible_count := 0

func _ready() -> void:
    hide()

func synchronize(surveillance: Object, observer_position: Vector3) -> void:
    if not is_instance_valid(surveillance):
        clear_icons()
        return
    var nearby: Array[Dictionary] = []
    for camera_id in surveillance.get_camera_ids():
        var data: Dictionary = surveillance.get_camera_information(camera_id)
        if data.is_empty() or not data.get("position") is Vector3:
            continue
        var position: Vector3 = data["position"]
        if not position.is_finite():
            continue
        var distance_sq := observer_position.distance_squared_to(position)
        if distance_sq > SCAN_RANGE * SCAN_RANGE:
            continue
        nearby.append({
            "position": position,
            "direction": data.get("direction", Vector3.ZERO),
            "powered": bool(data.get("powered", true)),
            "exposure_ratio": clampf(float(data.get("exposure_ratio", 0.0)), 0.0, 1.0),
            "distance_sq": distance_sq
        })
    nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance_sq"] < b["distance_sq"])
    visible_count = mini(nearby.size(), MAX_ICONS)
    if visible_count == 0:
        clear_icons()
        return
    show()
    var time := float(Time.get_ticks_msec()) * 0.001
    for i in range(visible_count):
        var icon := _get_icon(i)
        var data: Dictionary = nearby[i]
        var position: Vector3 = data["position"]
        icon.global_position = _icon_anchor(position, data["direction"])
        var color := ACTIVE_TINT if bool(data["powered"]) else OFF_TINT
        if bool(data["powered"]) and float(data["exposure_ratio"]) > 0.0:
            # Existing scanner refresh cadence, no animation loop.
            color.a = lerpf(0.55, 1.0, (sin(time * TAU * 0.8) + 1.0) * 0.5)
        icon.modulate = color
        icon.show()
    for i in range(visible_count, pool.size()):
        pool[i].hide()

func _icon_anchor(position: Vector3, raw_direction: Variant) -> Vector3:
    # The radar direction may be horizontal even for a ceiling camera.
    # Never push the icon upward into a mount, sign or ceiling.
    if not raw_direction is Vector3:
        return position + Vector3.DOWN * FALLBACK_DOWN
    var direction: Vector3 = raw_direction
    if not direction.is_finite() or direction.length_squared() < 0.0001:
        return position + Vector3.DOWN * FALLBACK_DOWN
    direction = direction.normalized()
    var horizontal := Vector3(direction.x, 0.0, direction.z)
    var drop := DOWN_OFFSET + maxf(-direction.y, 0.0) * CEILING_EXTRA
    return position + horizontal * FORWARD_OFFSET + Vector3.DOWN * drop

func clear_icons() -> void:
    visible_count = 0
    hide()
    for icon in pool:
        icon.hide()

func _get_icon(index: int) -> Sprite3D:
    if index < pool.size():
        return pool[index]
    if icon_texture == null:
        icon_texture = _make_texture()
    var icon := Sprite3D.new()
    icon.name = "CameraIcon_%02d" % index
    icon.texture = icon_texture
    icon.pixel_size = PIXEL_SIZE
    icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    icon.shaded = false
    icon.no_depth_test = false
    icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    add_child(icon)
    pool.append(icon)
    return icon

func _make_texture() -> Texture2D:
    # Rounded body, continuous trapezoidal lens. A clean, crisp outline
    # like the supplied design; no thick halo or extra symbols.
    var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
    var lens := [
        [Vector2(58, 43), Vector2(77, 32)],
        [Vector2(77, 32), Vector2(77, 64)],
        [Vector2(77, 64), Vector2(58, 53)]
    ]
    for y in range(TEXTURE_SIZE):
        for x in range(TEXTURE_SIZE):
            var p := Vector2(x, y)
            # Rounded rectangle from (18,32) to (58,64), radius 5 pixels.
            var q := (p - Vector2(38, 48)).abs() - Vector2(15, 11)
            var sd := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 5.0
            var distance := absf(sd)
            for segment in lens:
                var nearest := Geometry2D.get_closest_point_to_segment(p, segment[0], segment[1])
                distance = minf(distance, p.distance_to(nearest))
            var stroke := 1.0 - smoothstep(1.65, 2.45, distance)
            var halo := 0.08 * (1.0 - smoothstep(2.4, 4.3, distance))
            image.set_pixel(x, y, Color(1.0, 1.0, 1.0, maxf(stroke, halo)))
    return ImageTexture.create_from_image(image)
