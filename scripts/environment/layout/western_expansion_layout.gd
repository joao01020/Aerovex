extends RefCounted

const ROAD_WIDTH := 8.0
const SECONDARY_ROAD_WIDTH := 6.5

const SIDEWALK_WIDTH := 1.8
const SIDEWALK_HEIGHT := 0.15

const ROUNDABOUT_CENTER := Vector2(-54.0, 54.0)
const ROUNDABOUT_OUTER_RADIUS := 10.0
const ROUNDABOUT_INNER_RADIUS := 4.0

const SAMPLE_DISTANCE := 1.0

const PROTECTED_BOUNDARY_X := -18.0

const REMOVED_PARKS := [
    Vector2(-72.0, 72.0),
    Vector2(36.0, 72.0)
]

const PROTECTED_CONSTRUCTION_SITES := [
    Vector2(-72.0, 0.0),
    Vector2(-36.0, 0.0)
]


static func is_removed_park(position: Vector3) -> bool:
    var point := Vector2(position.x, position.z)

    for center in REMOVED_PARKS:
        if point.distance_to(center) < 0.1:
            return true

    return false


static func is_protected_region(position: Vector3) -> bool:
    return position.x >= PROTECTED_BOUNDARY_X


static func create_curve(points: PackedVector2Array) -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = 0.5

    for i in range(points.size()):
        var previous := points[maxi(0, i - 1)]
        var next := points[mini(points.size() - 1, i + 1)]
        var tangent := (next - previous) * 0.20

        var handle := Vector3(
            tangent.x,
            0.0,
            tangent.y
        )

        curve.add_point(
            Vector3(points[i].x, 0.0, points[i].y),
            -handle,
            handle
        )

    return curve


static func get_roundabout_points(
    radius: float,
    segments: int = 64
) -> PackedVector2Array:
    var points := PackedVector2Array()
    var count := maxi(segments, 16)

    for i in range(count):
        var angle := TAU * float(i) / float(count)

        points.append(
            ROUNDABOUT_CENTER + Vector2(
                cos(angle),
                sin(angle)
            ) * radius
        )

    return points


# Connect existing western access roads.
static func get_expansion_routes() -> Array[PackedVector2Array]:
    # Western secondary connections.
    var routes: Array[PackedVector2Array] = [
        PackedVector2Array([
            Vector2(-100.0, -54.0),
            Vector2(-98.0, -44.0),
            Vector2(-96.0, -30.0),
            Vector2(-100.0, -18.0)
        ]),
        PackedVector2Array([
            Vector2(-100.0, -18.0),
            Vector2(-105.0, -6.0),
            Vector2(-106.0, 8.0),
            Vector2(-105.0, 18.0)
        ])
    ]

    var north := get_external_connection(0, -145.0)
    var middle := get_external_connection(1, -152.0)
    var south := get_external_connection(3, -138.0)

    routes.append(
        PackedVector2Array([
            north,
            Vector2(-140.0, -46.0),
            Vector2(-143.0, -28.0),
            middle
        ])
    )

    routes.append(
        PackedVector2Array([
            middle,
            Vector2(-150.0, 3.0),
            Vector2(-144.0, 12.0),
            south
        ])
    )

    return routes


static func get_external_connection(
    route_index: int,
    target_x: float
) -> Vector2:
    var layout = preload(
        "res://scripts/environment/infrastructure/road_layout.gd"
    )

    var curve: Curve3D = layout.create_curve(route_index)
    var samples := curve.get_baked_points()

    var nearest := Vector2.ZERO
    var distance := INF

    for point in samples:
        var difference := absf(point.x - target_x)

        if difference < distance:
            distance = difference
            nearest = Vector2(point.x, point.z)

    return nearest
