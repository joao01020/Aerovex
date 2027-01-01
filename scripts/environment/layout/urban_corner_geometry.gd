extends RefCounted

const Layout = preload(
    "res://scripts/environment/layout/urban_road_layout.gd"
)

const BLOCK_SIZE := 28.0
const CORNER_SEGMENTS := 16
const CLEARANCE := 0.15

const TARGET_BLOCKS := [
    Vector2(-72.0, 36.0),
    Vector2(-36.0, 36.0),
    Vector2(-72.0, 72.0),
    Vector2(-36.0, 72.0)
]


static func affects_block(origin: Vector3) -> bool:
    var center := Vector2(origin.x, origin.z)

    for target in TARGET_BLOCKS:
        if center.distance_to(target) < 0.1:
            return true

    return false


static func get_block_polygon(
    center: Vector2
) -> PackedVector2Array:
    var half := BLOCK_SIZE * 0.5

    return PackedVector2Array([
        center + Vector2(-half, -half),
        center + Vector2(half, -half),
        center + Vector2(half, half),
        center + Vector2(-half, half)
    ])


static func get_clearance_polygon() -> PackedVector2Array:
    return Layout.get_roundabout_polygon(
        Layout.ROUNDABOUT_OUTER_RADIUS + CLEARANCE,
        64
    )


static func get_pavement_polygons(
    center: Vector2
) -> Array[PackedVector2Array]:
    var clipped := Geometry2D.clip_polygons(
        get_block_polygon(center),
        get_clearance_polygon()
    )

    var result: Array[PackedVector2Array] = []

    for polygon in clipped:
        result.append(smooth_corner_transitions(polygon))

    return result


static func smooth_corner_transitions(
    polygon: PackedVector2Array
) -> PackedVector2Array:
    var result := PackedVector2Array()

    for i in range(polygon.size()):
        var previous := polygon[
            (i - 1 + polygon.size()) % polygon.size()
        ]

        var current := polygon[i]
        var next := polygon[(i + 1) % polygon.size()]

        var incoming := (current - previous).normalized()
        var outgoing := (next - current).normalized()

        var near_roundabout := current.distance_to(
            Layout.ROUNDABOUT_CENTER
        ) < Layout.ROUNDABOUT_OUTER_RADIUS + 3.0

        if not near_roundabout or incoming.dot(outgoing) > 0.95:
            result.append(current)
            continue

        var trim := minf(
            1.2,
            minf(
                current.distance_to(previous) * 0.4,
                current.distance_to(next) * 0.4
            )
        )

        var start := current - incoming * trim
        var finish := current + outgoing * trim

        for segment in range(9):
            var t := float(segment) / 8.0
            var point := (
                start.lerp(current, t)
                .lerp(current.lerp(finish, t), t)
            )

            result.append(point)

    return result
