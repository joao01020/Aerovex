extends Control

signal visual_progress_changed(value: float)

const GREEN := Color("#39ff88")
const UPDATE_RATE := 30.0

var malware_active := false
var loading_progress: float = 0.0
var visual_progress: float = 0.0

var closed_line_ratio: float = 1.0:
    set(value):
        closed_line_ratio = clampf(value, 0.0, 1.0)
        queue_redraw()

var animation_time: float = 0.0
var last_update_usec: int = 0

var eye_openness: float = 1.0:
    set(value):
        eye_openness = clampf(value, 0.0, 1.0)
        queue_redraw()


var upper := PackedVector2Array()
var lower := PackedVector2Array()
var fibers: Array[PackedVector2Array] = []
var routes: Array[PackedVector2Array] = []
var nodes := PackedVector2Array()


func _ready() -> void:
    custom_minimum_size = Vector2(360, 230)
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    build_eye()

    var timer := Timer.new()
    timer.name = "EyeAnimationTimer"
    timer.wait_time = 1.0 / UPDATE_RATE
    timer.timeout.connect(update_animation)
    add_child(timer)
    last_update_usec = Time.get_ticks_usec()
    timer.ignore_time_scale = true

    timer.start()
    queue_redraw()


func set_loading_progress(value: float) -> void:
    loading_progress = clampf(value / 100.0, 0.0, 1.0)
    if loading_progress >= 1.0:
        visual_progress = 1.0
        visual_progress_changed.emit(100.0)
        queue_redraw()


func update_animation() -> void:
    if not is_visible_in_tree():
        return
    var now := Time.get_ticks_usec()

    var delta := clampf(
        float(now - last_update_usec) / 1000000.0,
        0.0,
        0.05
    )

    last_update_usec = now
    animation_time += delta
    var gap := absf(loading_progress - visual_progress)
    visual_progress = move_toward(
        visual_progress, loading_progress, delta * (0.35 + gap * 0.60)
    )
    visual_progress_changed.emit(visual_progress * 100.0)

    queue_redraw()


func build_eye() -> void:
    for i in range(65):
        var t := float(i) / 64.0
        var x := -1.0 + t * 2.0
        var y := sin(t * PI) * 0.46
        upper.append(Vector2(x, -y))
        lower.append(Vector2(x, y))

    # Electronic iris circuit tracks.
    fibers.clear()
    routes.clear()
    nodes.clear()

    fibers.append(PackedVector2Array([
        Vector2(-0.40, -0.10),
        Vector2(-0.31, -0.10),
        Vector2(-0.26, -0.15),
        Vector2(-0.26, -0.22),
        Vector2(-0.20, -0.28),
        Vector2(-0.09, -0.28),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.36, -0.19),
        Vector2(-0.32, -0.19),
        Vector2(-0.22, -0.29),
        Vector2(-0.22, -0.34),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.30, -0.28),
        Vector2(-0.25, -0.28),
        Vector2(-0.16, -0.37),
        Vector2(-0.10, -0.37),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.32, -0.05),
        Vector2(-0.22, -0.05),
        Vector2(-0.18, -0.09),
        Vector2(-0.18, -0.17),
        Vector2(-0.11, -0.24),
        Vector2(-0.05, -0.24),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.10, -0.19),
        Vector2(-0.04, -0.19),
        Vector2(0.01, -0.24),
        Vector2(0.08, -0.24),
        Vector2(0.13, -0.29),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.05, -0.40),
        Vector2(0.05, -0.34),
        Vector2(0.10, -0.29),
        Vector2(0.19, -0.29),
        Vector2(0.25, -0.23),
        Vector2(0.34, -0.23),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.16, -0.37),
        Vector2(0.21, -0.32),
        Vector2(0.26, -0.32),
        Vector2(0.32, -0.26),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.39, -0.12),
        Vector2(0.32, -0.12),
        Vector2(0.26, -0.18),
        Vector2(0.26, -0.21),
        Vector2(0.20, -0.27),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.33, -0.05),
        Vector2(0.25, -0.05),
        Vector2(0.20, -0.10),
        Vector2(0.20, -0.13),
        Vector2(0.14, -0.19),
        Vector2(0.09, -0.19),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.40, 0.03),
        Vector2(0.33, 0.03),
        Vector2(0.29, -0.01),
        Vector2(0.22, -0.01),
        Vector2(0.18, -0.05),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.40, 0.05),
        Vector2(-0.32, 0.05),
        Vector2(-0.27, 0.10),
        Vector2(-0.27, 0.19),
        Vector2(-0.20, 0.26),
        Vector2(-0.12, 0.26),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.35, 0.18),
        Vector2(-0.31, 0.18),
        Vector2(-0.22, 0.27),
        Vector2(-0.22, 0.33),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.30, 0.28),
        Vector2(-0.25, 0.28),
        Vector2(-0.16, 0.37),
        Vector2(-0.09, 0.37),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.32, 0.01),
        Vector2(-0.23, 0.01),
        Vector2(-0.19, 0.05),
        Vector2(-0.19, 0.13),
        Vector2(-0.12, 0.20),
        Vector2(-0.07, 0.20),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(-0.11, 0.30),
        Vector2(-0.04, 0.30),
        Vector2(0.02, 0.24),
        Vector2(0.08, 0.24),
        Vector2(0.12, 0.20),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.05, 0.40),
        Vector2(0.05, 0.35),
        Vector2(0.11, 0.29),
        Vector2(0.20, 0.29),
        Vector2(0.27, 0.22),
        Vector2(0.34, 0.22),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.16, 0.37),
        Vector2(0.21, 0.32),
        Vector2(0.27, 0.32),
        Vector2(0.32, 0.27),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.40, 0.12),
        Vector2(0.33, 0.12),
        Vector2(0.27, 0.18),
        Vector2(0.27, 0.21),
        Vector2(0.21, 0.27),
        Vector2(0.15, 0.27),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.34, 0.05),
        Vector2(0.26, 0.05),
        Vector2(0.21, 0.10),
        Vector2(0.21, 0.15),
        Vector2(0.14, 0.22),
        Vector2(0.08, 0.22),
    ]))

    fibers.append(PackedVector2Array([
        Vector2(0.40, -0.03),
        Vector2(0.34, -0.03),
        Vector2(0.29, 0.02),
        Vector2(0.23, 0.02),
        Vector2(0.19, 0.06),
    ]))

    # Selected circuits carry animated data packets.
    for i in range(0, fibers.size(), 2):
        routes.append(fibers[i])
        nodes.append(fibers[i][0])


func _draw() -> void:
    if malware_active:
        return

    if upper.is_empty():
        return

    var center := size * 0.5
    var scale_factor := minf(size.x * 0.44, size.y * 0.85) * 0.72
    if eye_openness <= 0.001:
        var half_width := (
            scale_factor * closed_line_ratio
        )

        if half_width <= 1.5:
            draw_circle(
                center,
                5.0,
                Color(0.22, 1.0, 0.53, 0.10)
            )

            draw_circle(
                center,
                2.2,
                Color("#a0ffbf")
            )

        else:
            var left := center - Vector2(half_width, 0)
            var right := center + Vector2(half_width, 0)

            draw_line(
                left,
                right,
                GREEN,
                1.3,
                true
            )

            if closed_line_ratio < 0.999:
                draw_circle(left, 2.0, GREEN)
                draw_circle(right, 2.0, GREEN)

        return

    var p := visual_progress

    draw_reveal(upper, center, scale_factor, maxf(0.018, smoothstep(0.0, 0.32, p)), GREEN, 1.3)
    draw_reveal(lower, center, scale_factor, smoothstep(0.12, 0.48, p), GREEN, 1.3)

    var iris := smoothstep(0.22, 0.64, p)
    if iris > 0.0:
        draw_arc(center, scale_factor * 0.43, -PI * 0.5, -PI * 0.5 + TAU * iris, 80, GREEN, 1.2, true)

    var rotation := animation_time * 0.055
    # Progressive circuit energization.

    for i in range(fibers.size()):
        var threshold := (
            0.30
            + float(i) / float(maxi(1, fibers.size() - 1)) * 0.60
        )

        var reveal := smoothstep(
            threshold,
            threshold + 0.10,
            p
        )

        if reveal <= 0.0:
            continue

        var track := fibers[i]

        var activation := smoothstep(
            0.0,
            0.20,
            reveal
        )

        var surge := sin(reveal * PI)

        # Subtle electrical glow.

        draw_reveal(
            track,
            center,
            scale_factor,
            reveal,
            Color(
                0.22, 1.0, 0.53,
                (0.055 + surge * 0.13) * activation
            ),
            3.2,
            rotation
        )

        # Illuminated circuit track.

        draw_reveal(
            track,
            center,
            scale_factor,
            reveal,
            Color(
                0.22, 1.0, 0.53,
                (0.48 + surge * 0.42) * activation
            ),
            1.0,
            rotation
        )

        # Energy pulse at the advancing end.

        if reveal < 0.999:
            var cursor := (
                reveal * float(track.size() - 1)
            )

            var index := mini(
                int(cursor),
                track.size() - 2
            )

            var tip := track[index].lerp(
                track[index + 1],
                cursor - float(index)
            )

            var position := (
                center
                + tip.rotated(rotation) * scale_factor
            )

            draw_circle(
                position,
                3.8,
                Color(0.22, 1.0, 0.53, 0.15)
            )

            draw_circle(
                position,
                1.7,
                Color("#a0ffbf")
            )

    for i in range(routes.size()):
        var track_index := i * 2

        var threshold := (
            0.30
            + float(track_index) / float(maxi(1, fibers.size() - 1)) * 0.60
        )

        var reveal := smoothstep(
            threshold,
            threshold + 0.10,
            p
        )
        if reveal <= 0.0:
            continue
        draw_reveal(routes[i], center, scale_factor, reveal,
            Color(0.42, 1.0, 0.64, 0.75), 1.0, rotation)
        var node_pos := center + nodes[i].rotated(rotation) * scale_factor
        draw_circle(node_pos, 4.5, Color(0.22, 1.0, 0.53, 0.10))
        draw_circle(node_pos, 1.8, Color("#a0ffbf"))

        var t := fposmod(animation_time * 0.48 + float(i) * 0.17, 1.0) * reveal
        var route := routes[i]
        var at := t * float(route.size() - 1)
        var segment := mini(int(at), route.size() - 2)
        var packet := route[segment].lerp(route[segment + 1], at - float(segment))
        draw_circle(center + packet.rotated(rotation) * scale_factor, 1.6, GREEN)

    var pupil := smoothstep(0.36, 0.72, p)
    if pupil > 0.0:
        draw_arc(center, scale_factor * 0.16, -PI * 0.5, -PI * 0.5 + TAU * pupil, 48, GREEN, 1.5, true)
    draw_binary(center, scale_factor)

    if loading_progress >= 0.95 and iris > 0.0:
        var pulse := sin(animation_time * 7.0) * 0.5 + 0.5
        draw_arc(center, scale_factor * 0.43 + pulse * 5.0,
            -PI * 0.5, -PI * 0.5 + TAU * iris, 80,
            Color(0.22, 1.0, 0.53, 0.12 + pulse * 0.22), 1.5, true)


    if eye_openness < 0.999:
        draw_eyelids(center, scale_factor)


func draw_eyelids(
    center: Vector2,
    scale_factor: float
) -> void:
    var mask_color := Color("#101416")
    var segments := 72

    for i in range(segments):
        var x1 := size.x * float(i) / float(segments)
        var x2 := size.x * float(i + 1) / float(segments)

        var middle := (x1 + x2) * 0.5

        var local_x := clampf(
            (middle - center.x) / scale_factor,
            -1.0,
            1.0
        )

        var t := (local_x + 1.0) * 0.5

        var height := (
            sin(t * PI)
            * 0.46
            * scale_factor
            * eye_openness
        )

        var top_y := center.y - height
        var bottom_y := center.y + height

        var width := x2 - x1 + 0.5

        draw_rect(
            Rect2(x1, 0, width, top_y),
            mask_color
        )

        draw_rect(
            Rect2(
                x1,
                bottom_y,
                width,
                maxf(0.0, size.y - bottom_y)
            ),
            mask_color
        )

    var top := PackedVector2Array()
    var bottom := PackedVector2Array()

    for point in upper:
        top.append(
            center + Vector2(
                point.x,
                point.y * eye_openness
            ) * scale_factor
        )

    for point in lower:
        bottom.append(
            center + Vector2(
                point.x,
                point.y * eye_openness
            ) * scale_factor
        )

    draw_polyline(top, GREEN, 1.3, true)
    draw_polyline(bottom, GREEN, 1.3, true)


func play_final_blink() -> void:
    var blink := create_tween()

    blink.set_pause_mode(
        Tween.TWEEN_PAUSE_PROCESS
    )

    blink.set_ignore_time_scale(true)

    blink.tween_property(
        self,
        "eye_openness",
        0.0,
        0.17
    ).set_trans(
        Tween.TRANS_SINE
    )

    blink.tween_interval(0.06)

    blink.tween_property(
        self,
        "closed_line_ratio",
        0.0,
        0.32
    ).set_trans(
        Tween.TRANS_CUBIC
    ).set_ease(
        Tween.EASE_IN_OUT
    )

    await blink.finished


func play_final_malware() -> void:
    # Leave the existing blink and contraction untouched.
    var eye_timer := get_node_or_null("EyeAnimationTimer") as Timer
    if eye_timer != null:
        eye_timer.stop()

    var symbol := preload(
        "res://scripts/core/startup/malware_transition.gd"
    ).new()
    symbol.name = "MalwareSymbol"
    add_child(symbol)
    symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    malware_active = true
    queue_redraw()
    await symbol.play_formation()


func draw_reveal(points: PackedVector2Array, center: Vector2,
        scale_factor: float, reveal: float, color: Color,
        width: float, rotation: float = 0.0) -> void:
    if reveal <= 0.0 or points.size() < 2:
        return
    var end_index := clampf(reveal, 0.0, 1.0) * float(points.size() - 1)
    var last := int(end_index)
    var path := PackedVector2Array()
    for i in range(last + 1):
        path.append(center + points[i].rotated(rotation) * scale_factor)
    if last < points.size() - 1:
        var tip := points[last].lerp(points[last + 1], end_index - float(last))
        path.append(center + tip.rotated(rotation) * scale_factor)
    if path.size() >= 2:
        draw_polyline(path, color, width, true)


func draw_binary(center: Vector2, scale_factor: float) -> void:
    var font := ThemeDB.fallback_font
    var tick := int(animation_time * 3.0)
    for i in range(12):
        if visual_progress < 0.35 + float(i) * 0.045:
            continue
        var angle := float(i) / 12.0 * TAU - animation_time * 0.045
        var position := center + Vector2.from_angle(angle) * scale_factor * 0.34
        var binary := ""
        for j in range(3):
            binary += str(((tick * 13 + i * 37 + j * 17) >> (j % 3)) & 1)
        draw_string(font, position - Vector2(9, -3), binary,
            HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.40, 1.0, 0.62, 0.85))
