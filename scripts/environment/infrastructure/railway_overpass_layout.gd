extends RefCounted

const DECK_HEIGHT := 9.0
const AvenueLayout = preload("res://scripts/environment/infrastructure/western_avenue_layout.gd")
const WIDTH := AvenueLayout.WIDTH

const POINTS := [
    Vector3(-245, 0, 180),
    Vector3(-245, 0, 230),
    Vector3(-245, 0, 260),
    Vector3(-250.33, 0, 286.79),
    Vector3(-265.50, 0, 309.50),
    Vector3(-288.21, 0, 324.67),
    Vector3(-315, 0, 330),
    Vector3(-355, 0, 330),
    Vector3(-400, 0, 330),
    Vector3(-460, 0, 330)
]


static func create_curve() -> Curve3D:
    var curve := Curve3D.new()
    curve.bake_interval = 1.0

    for i in range(POINTS.size()):
        var point: Vector3 = POINTS[i]
        var tangent := Vector3.ZERO

        if i == 0:
            tangent = (POINTS[1] - point) / 3.0
        elif i == POINTS.size() - 1:
            tangent = (point - POINTS[i - 1]) / 3.0
        else:
            tangent = (
                POINTS[i + 1] - POINTS[i - 1]
            ) / 6.0

        curve.add_point(point, -tangent, tangent)

    return curve


static func surface_height(
    distance: float,
    total_length: float
) -> float:
    var ascent := smoothstep(0.0, 110.0, distance)

    var descent := smoothstep(
        0.0, 110.0, total_length - distance
    )

    return lerpf(
        0.08,
        DECK_HEIGHT,
        ascent * descent
    )
