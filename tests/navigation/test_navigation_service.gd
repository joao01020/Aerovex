extends SceneTree

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const NavigationService = preload(
    "res://scripts/navigation/navigation_service.gd"
)

var passed: int = 0
var total: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func _initialize() -> void:
    var map := CityMapData.new()
    var navigation := NavigationService.new(map)

    check(
        navigation.create_road_points().size() == 32,
        "Road graph points"
    )

    check(
        navigation.shares_road(
            Vector2(18, -54),
            Vector2(18, 54)
        ),
        "Shared vertical road"
    )

    check(
        navigation.shares_road(
            Vector2(-54, 18),
            Vector2(54, 18)
        ),
        "Shared horizontal road"
    )

    check(
        not navigation.shares_road(
            Vector2(-54, -54),
            Vector2(54, 54)
        ),
        "Reject diagonal road connection"
    )

    var route := navigation.calculate_road_route(
        Vector2(18, -54),
        Vector2(18, 54)
    )

    check(
        not route.is_empty(),
        "Calculate vertical route"
    )

    check(
        route[0] == Vector2(18, -54),
        "Route origin"
    )

    check(
        route[route.size() - 1] == Vector2(18, 54),
        "Route destination"
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            108.0
        ),
        "Vertical route distance"
    )

    route = navigation.calculate_road_route(
        Vector2(-54, -54),
        Vector2(54, 54)
    )

    check(
        not route.is_empty(),
        "Calculate cross-city route"
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            216.0
        ),
        "Shortest cross-city route"
    )

    var valid_segments: bool = true

    for i in range(1, route.size()):
        if not navigation.shares_road(
            route[i - 1], route[i]
        ):
            valid_segments = false

    check(
        valid_segments,
        "Route follows road network"
    )

    route = navigation.calculate_road_route(
        Vector2(18, 3),
        Vector2(18, 10)
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            7.0
        ),
        "Avoid unnecessary intersections"
    )

    route = navigation.calculate_road_route(
        Vector2(20, 5),
        Vector2(52, 20)
    )

    check(
        route[0] == map.project_to_road(
            Vector2(20, 5)
        ),
        "Project origin to road"
    )

    check(
        route[route.size() - 1] == map.project_to_road(
            Vector2(52, 20)
        ),
        "Project destination to road"
    )

    route = navigation.calculate_road_route(
        Vector2(18, 18),
        Vector2(18, 18)
    )

    check(
        route.size() == 1,
        "Identical origin and destination"
    )

    check(
        navigation.get_route_distance(route) == 0.0,
        "Zero distance route"
    )

    route = navigation.calculate_road_route(
        Vector2(100, 100),
        Vector2(-100, -100)
    )

    check(
        not route.is_empty(),
        "Route from external city positions"
    )

    check(
        map.is_on_road(route[0]),
        "External origin projected to road"
    )

    check(
        map.is_on_road(route[route.size() - 1]),
        "External destination projected to road"
    )

    check(
        navigation.calculate_road_route(
            Vector2(INF, 0),
            Vector2.ZERO
        ).is_empty(),
        "Reject infinite origin"
    )

    check(
        navigation.calculate_road_route(
            Vector2.ZERO,
            Vector2(NAN, 0)
        ).is_empty(),
        "Reject invalid destination"
    )

    route = navigation.calculate_drone_route(
        Vector2.ZERO,
        Vector2(30, 40)
    )

    check(
        route.size() == 2,
        "Direct drone route"
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            50.0
        ),
        "Drone route distance"
    )

    check(
        navigation.calculate_drone_route(
            Vector2.ZERO,
            Vector2.ZERO
        ).size() == 1,
        "Stationary drone route"
    )

    check(
        navigation.calculate_drone_route(
            Vector2.ZERO,
            Vector2(INF, 0)
        ).is_empty(),
        "Reject invalid drone destination"
    )

    check(
        navigation.get_direct_distance(
            Vector2.ZERO,
            Vector2(3, 4)
        ) == 5.0,
        "Direct distance calculation"
    )

    check(
        navigation.get_route_distance(
            PackedVector2Array()
        ) == 0.0,
        "Empty route distance"
    )

    route = navigation.calculate_world_route(
        Vector3(18, 10, -54),
        Vector3(18, 20, 54)
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            108.0
        ),
        "World coordinate road navigation"
    )

    route = navigation.calculate_world_route(
        Vector3(0, 20, 0),
        Vector3(30, 40, 40),
        true
    )

    check(
        is_equal_approx(
            navigation.get_route_distance(route),
            50.0
        ),
        "World coordinate drone navigation"
    )

    var expanded := NavigationService.new(
        CityMapData.new(7, 30, 10)
    )

    check(
        expanded.create_road_points().size() == 60,
        "Expanded city road graph"
    )

    route = expanded.calculate_road_route(
        Vector2(-100, -100),
        Vector2(100, 100)
    )

    check(
        is_equal_approx(
            expanded.get_route_distance(route),
            400.0
        ),
        "Expanded city shortest route"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
