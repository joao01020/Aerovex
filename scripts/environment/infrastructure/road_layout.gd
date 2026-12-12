extends RefCounted

const ROAD_WIDTH := 8.0
const SAMPLE_DISTANCE := 1.0

const ROUTES := [
    [
        Vector3(-84, 0, -54),
        Vector3(-108, 0, -54),
        Vector3(-135, 0, -72),
        Vector3(-165, 0, -85),
        Vector3(-195, 0, -72),
        Vector3(-220, 0, -48)
    ],
    [
        Vector3(-84, 0, -18),
        Vector3(-108, 0, -18),
        Vector3(-130, 0, -8),
        Vector3(-155, 0, 5),
        Vector3(-185, 0, 0),
        Vector3(-215, 0, -12)
    ],
    [
        Vector3(-84, 0, 54),
        Vector3(-108, 0, 54),
        Vector3(-135, 0, 72),
        Vector3(-165, 0, 85),
        Vector3(-195, 0, 75),
        Vector3(-220, 0, 48)
    ],
    [
        Vector3(-84, 0, 18),
        Vector3(-105, 0, 18),
        Vector3(-130, 0, 25),
        Vector3(-155, 0, 36),
        Vector3(-185, 0, 43),
        Vector3(-210, 0, 34),
        Vector3(-235, 0, 20)
    ]
]


static func create_curve(index: int) -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = SAMPLE_DISTANCE

    var points: Array = ROUTES[index]

    for i in range(points.size()):
        var point: Vector3 = points[i]
        var tangent := Vector3.ZERO

        if i == 0:
            tangent = (points[1] - point) / 3.0
        elif i == points.size() - 1:
            tangent = (point - points[i - 1]) / 3.0
        else:
            tangent = (points[i + 1] - points[i - 1]) / 6.0

        curve.add_point(point, -tangent, tangent)

    return curve


static func viaduct_height(distance: float) -> float:
    return 8.0 \
        * smoothstep(8.0, 42.0, distance) \
        * (1.0 - smoothstep(105.0, 138.0, distance))
