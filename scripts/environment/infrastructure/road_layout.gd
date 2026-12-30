extends RefCounted

const ROAD_WIDTH := 8.0
const SAMPLE_DISTANCE := 1.0

const ROUTES := [
    [
        Vector3(-84, 0, -54),
        Vector3(-106, 0, -54),
        Vector3(-128, 0, -57),
        Vector3(-150, 0, -61),
        Vector3(-172, 0, -61),
        Vector3(-194, 0, -56),
        Vector3(-216, 0, -50),
        Vector3(-237, 0, -48)
    ],
    [
        Vector3(-84, 0, -18),
        Vector3(-104, 0, -18),
        Vector3(-126, 0, -15),
        Vector3(-150, 0, -9),
        Vector3(-174, 0, -6),
        Vector3(-196, 0, -8),
        Vector3(-218, 0, -12),
        Vector3(-237, 0, -12)
    ],
    [
        Vector3(-84, 0, 54),
        Vector3(-108, 0, 54),
        Vector3(-135, 0, 72),
        Vector3(-165, 0, 85),
        Vector3(-195, 0, 75),
        Vector3(-220, 0, 48),
        Vector3(-229, 0, 48),
        Vector3(-237, 0, 48)
    ],
    [
        Vector3(-84, 0, 18),
        Vector3(-105, 0, 18),
        Vector3(-130, 0, 20),
        Vector3(-155, 0, 20),
        Vector3(-185, 0, 20),
        Vector3(-210, 0, 20),
        Vector3(-229, 0, 20),
        Vector3(-237, 0, 20)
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
    return 4.0 \
        * smoothstep(0.0, 76.0, distance) \
        * (1.0 - smoothstep(76.0, 152.0, distance))
