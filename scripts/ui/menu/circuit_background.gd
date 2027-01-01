extends Control

const CIRCUIT_COLOR := Color("#39ff88")
const TRACK_COUNT := 10

const UPDATE_RATE := 20.0
const ENERGY_SPEED := 0.8
const TRACK_DELAY := 0.65
const ENERGY_INTENSITY := 0.45

var animation_time := 0.0
var animation_timer: Timer


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)

    animation_timer = Timer.new()
    animation_timer.name = "CircuitEnergyTimer"
    animation_timer.wait_time = 1.0 / UPDATE_RATE
    animation_timer.ignore_time_scale = true
    animation_timer.timeout.connect(update_energy)

    add_child(animation_timer)
    animation_timer.start()

    queue_redraw()


func update_energy() -> void:
    if not is_visible_in_tree():
        return

    animation_time = fposmod(
        animation_time + 1.0 / UPDATE_RATE,
        TAU / ENERGY_SPEED
    )

    queue_redraw()


func get_energy(index: int, phase: float) -> float:
    var wave := sin(
        animation_time * ENERGY_SPEED
        - float(index) * TRACK_DELAY
        + phase
    )

    return pow(maxf(0.0, wave), 8.0)


func draw_track(
    points: PackedVector2Array,
    index: int,
    phase: float,
    scale_factor: float
) -> void:
    var energy := get_energy(index, phase)

    var color := CIRCUIT_COLOR

    color.a = (
        0.07
        + float(index) * 0.009
        + energy * ENERGY_INTENSITY
    )

    var width := maxf(
        1.0, 1.4 * scale_factor
    )

    var terminal := points[points.size() - 1]
    var radius := 5.0 * scale_factor

    # Soft glow during energization.
    if energy > 0.05:
        var glow := CIRCUIT_COLOR
        glow.a = energy * 0.065

        draw_polyline(
            points,
            glow,
            width * 3.0,
            true
        )

        draw_arc(
            terminal,
            radius + 2.0,
            0.0, TAU, 24,
            glow, width * 2.0, true
        )

    # Original circuit geometry.
    draw_polyline(
        points, color, width, true
    )

    draw_arc(
        terminal,
        radius,
        0.0, TAU, 24,
        color, width, true
    )


func _draw() -> void:
    if size.x <= 0.0 or size.y <= 0.0:
        return

    var scale_factor := minf(
        size.x / 1280.0,
        size.y / 720.0
    )

    for index in range(TRACK_COUNT):
        var i := float(index)

        var points := PackedVector2Array([
            Vector2(26.0 + i * 24.0, 0.0),
            Vector2(
                26.0 + i * 24.0,
                65.0 + i * 21.0
            ),
            Vector2(
                92.0 + i * 24.0,
                131.0 + i * 21.0
            ),
            Vector2(
                92.0 + i * 24.0,
                260.0 + i * 13.0
            )
        ])

        var left := PackedVector2Array()
        var right := PackedVector2Array()

        for point in points:
            var scaled := point * scale_factor

            left.append(scaled)
            right.append(size - scaled)

        draw_track(
            left, index, 0.0, scale_factor
        )

        draw_track(
            right, index, PI, scale_factor
        )
