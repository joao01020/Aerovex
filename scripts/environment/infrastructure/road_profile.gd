extends RefCounted

const MAX_GRADE := 0.08
const MIN_RADIUS := 50.0
const SAMPLE_DISTANCE := 1.0

var points: Array[Vector3] = []
var distances: Array[float] = []
var length: float = 0.0


func generate(
    curve: Curve3D,
    start_height: float,
    end_height: float,
    crest_height: float
) -> void:
    points.clear()
    distances.clear()

    length = curve.get_baked_length()

    if length <= 0.0:
        return

    var count := ceili(length / SAMPLE_DISTANCE)

    for i in range(count + 1):
        var distance := minf(
            float(i) * SAMPLE_DISTANCE,
            length
        )

        var point := curve.sample_baked(distance)

        point.y = calculate_height(
            distance,
            start_height,
            end_height,
            crest_height
        )

        points.append(point)
        distances.append(distance)


func calculate_height(
    distance: float,
    start_height: float,
    end_height: float,
    crest_height: float
) -> float:
    var progress := clampf(distance / length, 0.0, 1.0)

    if progress <= 0.5:
        return lerpf(
            start_height,
            crest_height,
            smoothstep(0.0, 0.5, progress)
        )

    return lerpf(
        crest_height,
        end_height,
        smoothstep(0.5, 1.0, progress)
    )


func get_maximum_grade() -> float:
    var maximum := 0.0

    for i in range(1, points.size()):
        var delta := points[i] - points[i - 1]
        var horizontal := Vector2(delta.x, delta.z).length()

        if horizontal > 0.001:
            maximum = maxf(
                maximum,
                absf(delta.y) / horizontal
            )

    return maximum


func get_nearest_sample(position: Vector2) -> Vector2:
    var nearest_distance := INF
    var nearest_height := 0.0

    for i in range(points.size() - 1):
        var a := Vector2(points[i].x, points[i].z)
        var b := Vector2(points[i + 1].x, points[i + 1].z)
        var segment := b - a

        if segment.length_squared() < 0.000001:
            continue

        var t := clampf(
            (position - a).dot(segment)
            / segment.length_squared(),
            0.0,
            1.0
        )

        var closest := a + segment * t
        var distance := position.distance_to(closest)

        if distance < nearest_distance:
            nearest_distance = distance
            nearest_height = lerpf(
                points[i].y,
                points[i + 1].y,
                t
            )

    return Vector2(nearest_distance, nearest_height)


func shape_terrain(
    position: Vector2,
    original_height: float,
    half_width: float,
    elevated: bool = false
) -> float:
    var sample := get_nearest_sample(position)

    var inner_width := half_width + 6.0
    var outer_width := half_width + 14.0

    if sample.x >= outer_width:
        return original_height

    var target := sample.y - 0.45

    if elevated:
        target = minf(original_height, target)

    var influence := 1.0 - smoothstep(
        inner_width,
        outer_width,
        sample.x
    )

    return lerpf(
        original_height,
        target,
        influence
    )
