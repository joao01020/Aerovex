extends RefCounted

const ROAD_WIDTH := 6.5
const SAMPLE_DISTANCE := 1.0

const PLAYER_RESIDENCE := Vector3(29.5, 0.0, -6.5)

const ROUTES := [
    [
        Vector2(18, -18),
        Vector2(34, -18),
        Vector2(48, -29),
        Vector2(64, -30),
        Vector2(76, -18),
        Vector2(86, -14)
    ],
    [
        Vector2(18, 18),
        Vector2(33, 18),
        Vector2(47, 29),
        Vector2(64, 32),
        Vector2(74, 22),
        Vector2(80, 18),
        Vector2(86, 18)
    ],
    [
        Vector2(48, -29),
        Vector2(51, -12),
        Vector2(57, 5),
        Vector2(64, 32)
    ],
    [
        Vector2(76, -18),
        Vector2(78, -37),
        Vector2(72, -46),
        Vector2(72, -54)
    ]
]


static func create_curve(index: int) -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = 0.5

    var route: Array = ROUTES[index]

    for i in range(route.size()):
        var point: Vector2 = route[i]

        var previous: Vector2 = route[maxi(i - 1, 0)]
        var next: Vector2 = route[mini(i + 1, route.size() - 1)]

        var tangent := (next - previous) * 0.20

        var handle := Vector3(
            tangent.x,
            0.0,
            tangent.y
        )

        curve.add_point(
            Vector3(point.x, 0.0, point.y),
            -handle,
            handle
        )

    return curve


static func get_road_samples(index: int) -> PackedVector3Array:
    var curve := create_curve(index)
    var length := curve.get_baked_length()

    var points := PackedVector3Array()
    var count := ceili(length / SAMPLE_DISTANCE)

    for i in range(count + 1):
        points.append(
            curve.sample_baked(
                minf(float(i) * SAMPLE_DISTANCE, length)
            )
        )

    return points


static func distance_to_road(position: Vector3) -> float:
    var nearest := INF

    for index in range(ROUTES.size()):
        var curve := create_curve(index)
        var closest := curve.get_closest_point(position)

        nearest = minf(
            nearest,
            Vector2(position.x, position.z).distance_to(
                Vector2(closest.x, closest.z)
            )
        )

    return nearest


static func can_place_house(position: Vector3) -> bool:
    if position.distance_to(PLAYER_RESIDENCE) < 0.1:
        return false

    return distance_to_road(position) >= ROAD_WIDTH * 0.5 + 6.8
