extends RefCounted

const RoadLayout = preload(
    "res://scripts/environment/infrastructure/road_layout.gd"
)

const AvenueLayout = preload(
    "res://scripts/environment/infrastructure/western_avenue_layout.gd"
)

const SubstationLayout = preload(
    "res://scripts/environment/infrastructure/substation_layout.gd"
)

const RiverLayout = preload(
    "res://scripts/environment/infrastructure/river_layout.gd"
)

const HILL_CENTER := Vector2(-160.0, 140.0)

const NORTH_HEIGHT := 0.0
const EAST_TERRACE_HEIGHT := 4.5
const WEST_TERRACE_HEIGHT := 7.5

const EAST_TERRACE := Rect2(
    -125.0, 74.0, 35.0, 48.0
)

const WEST_TERRACE := Rect2(
    -231.0, 99.0, 38.0, 54.0
)

var route_two_samples: PackedVector3Array = (
    RoadLayout.create_curve(2).get_baked_points()
)


func area_weight(
    point: Vector2,
    area: Rect2,
    transition: float
) -> float:
    if not area.has_point(point):
        return 0.0

    var edge := minf(
        minf(
            point.x - area.position.x,
            area.end.x - point.x
        ),
        minf(
            point.y - area.position.y,
            area.end.y - point.y
        )
    )

    return smoothstep(
        0.0,
        transition,
        edge
    )


func northern_weight(point: Vector2) -> float:
    var north_edge := lerpf(
        -175.0,
        -195.0,
        clampf(
            (point.x + 235.0) / 145.0,
            0.0,
            1.0
        )
    )

    var area := Rect2(
        -235.0,
        north_edge,
        145.0,
        32.0 - north_edge
    )

    return area_weight(
        point, area, 12.0
    )


func get_infrastructure_weight(
    point: Vector2,
    road_profiles: Dictionary
) -> float:
    var influence := 1.0

    # Preserve existing graded road corridors.
    for index in road_profiles:
        var profile = road_profiles[index]
        var sample: Vector2 = profile.get_nearest_sample(point)

        var radius := 10.0

        if index == 1:
            radius = 18.0

        influence = minf(
            influence,
            smoothstep(
                radius,
                radius + 8.0,
                sample.x
            )
        )

    # Protect the southern external route.
    var nearest := INF

    for sample in route_two_samples:
        nearest = minf(
            nearest,
            point.distance_to(
                Vector2(sample.x, sample.z)
            )
        )

    influence = minf(
        influence,
        smoothstep(18.0, 26.0, nearest)
    )

    # Protect western avenue.
    influence = minf(
        influence,
        smoothstep(
            18.0,
            26.0,
            absf(point.x - AvenueLayout.CENTER_X)
        )
    )

    # Protect the existing electrical substation.
    var substation := Vector2(
        SubstationLayout.CENTER.x,
        SubstationLayout.CENTER.z
    )

    influence = minf(
        influence,
        smoothstep(
            35.0,
            45.0,
            point.distance_to(substation)
        )
    )

    return influence


func shape_height(
    x: float,
    z: float,
    original_height: float,
    road_profiles: Dictionary
) -> float:
    var point := Vector2(x, z)

    # Existing city and external infrastructure.
    if x >= -86.0 or x <= -235.0:
        return original_height

    var weight := northern_weight(point)
    var target := NORTH_HEIGHT

    var east_weight := area_weight(
        point,
        EAST_TERRACE,
        10.0
    )

    if east_weight > weight:
        weight = east_weight
        target = EAST_TERRACE_HEIGHT

    var west_weight := area_weight(
        point,
        WEST_TERRACE,
        12.0
    )

    if west_weight > weight:
        weight = west_weight
        target = WEST_TERRACE_HEIGHT

    if weight <= 0.0:
        return original_height

    # Avoid modifying existing river shaping.
    if (
        not is_equal_approx(
            RiverLayout.shape_height(x, z, 0.0),
            0.0
        )
        or not is_equal_approx(
            RiverLayout.shape_height(x, z, 10.0),
            10.0
        )
    ):
        return original_height

    # Preserve the natural hill and its summit.
    weight = minf(
        weight,
        smoothstep(
            30.0,
            42.0,
            point.distance_to(HILL_CENTER)
        )
    )

    weight = minf(
        weight,
        get_infrastructure_weight(
            point, road_profiles
        )
    )

    return lerpf(
        original_height,
        target,
        weight
    )
