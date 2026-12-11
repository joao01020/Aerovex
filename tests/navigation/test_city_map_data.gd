extends SceneTree

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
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

    check(map.blocks == 5, "Default block count")

    check(
        map.block_size == 28.0,
        "Default block size"
    )

    check(
        map.road_width == 8.0,
        "Default road width"
    )

    check(map.spacing == 36.0, "Block spacing")

    check(map.extent == 86.0, "City extent")

    check(
        map.get_city_size() == 172.0,
        "Total city size"
    )

    check(
        map.get_blocks().size() == 25,
        "Generate 25 city blocks"
    )

    check(
        map.get_block_center(0, 0)
        == Vector2(-72, -72),
        "First block coordinates"
    )

    check(
        map.get_block_center(2, 2)
        == Vector2.ZERO,
        "Central block coordinates"
    )

    check(
        map.get_block_center(4, 4)
        == Vector2(72, 72),
        "Last block coordinates"
    )

    check(
        map.get_block_rect(2, 2)
        == Rect2(-14, -14, 28, 28),
        "Central block bounds"
    )

    check(
        map.get_city_bounds()
        == Rect2(-86, -86, 172, 172),
        "City bounds"
    )

    var roads := map.get_road_centers()

    check(roads.size() == 4, "Road axis count")

    check(
        roads == PackedFloat32Array(
            [-54.0, -18.0, 18.0, 54.0]
        ),
        "Road center coordinates"
    )

    check(
        map.get_road_rects().size() == 8,
        "Road geometry count"
    )

    check(
        map.get_intersections().size() == 16,
        "Intersection count"
    )

    check(
        map.get_intersections().has(
            Vector2(-18, 18)
        ),
        "Intersection coordinates"
    )

    check(
        map.world_to_map(Vector3(10, 50, -20))
        == Vector2(10, -20),
        "World to map conversion"
    )

    check(
        map.map_to_world(Vector2(10, -20), 5.0)
        == Vector3(10, 5, -20),
        "Map to world conversion"
    )

    check(
        map.is_inside_city(Vector2.ZERO),
        "Position inside city"
    )

    check(
        map.is_inside_city(Vector2(86, 86)),
        "Position on city boundary"
    )

    check(
        not map.is_inside_city(Vector2(100, 0)),
        "Position outside city"
    )

    check(
        map.is_on_road(Vector2(18, 0)),
        "Vertical road detection"
    )

    check(
        map.is_on_road(Vector2(0, -54)),
        "Horizontal road detection"
    )

    check(
        map.is_on_road(Vector2(22, 0)),
        "Road edge detection"
    )

    check(
        not map.is_on_road(Vector2.ZERO),
        "Block is not a road"
    )

    check(
        not map.is_on_road(Vector2(18, 100)),
        "Reject road outside city"
    )

    check(
        map.get_nearest_intersection(
            Vector2(20, 22)
        ) == Vector2(18, 18),
        "Nearest intersection"
    )

    check(
        map.project_to_road(Vector2(20, 5))
        == Vector2(18, 5),
        "Project to vertical road"
    )

    check(
        map.project_to_road(Vector2(3, 52))
        == Vector2(3, 54),
        "Project to horizontal road"
    )

    check(
        map.is_on_road(
            map.project_to_road(Vector2(100, 100))
        ),
        "Project external position to city road"
    )

    var expanded := CityMapData.new(7, 30, 10)

    check(
        expanded.get_blocks().size() == 49,
        "Expanded city blocks"
    )

    check(
        expanded.get_city_size() == 270.0,
        "Expanded city size"
    )

    check(
        expanded.get_intersections().size() == 36,
        "Expanded city intersections"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
