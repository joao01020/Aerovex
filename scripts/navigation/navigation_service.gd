extends RefCounted

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const EPSILON: float = 0.001

var map_data: CityMapData


func _init(city_map: CityMapData) -> void:
    map_data = city_map


func add_unique_point(
    points: PackedVector2Array,
    position: Vector2
) -> int:
    for i in range(points.size()):
        if points[i].distance_to(position) < EPSILON:
            return i

    points.append(position)

    return points.size() - 1


func shares_road(
    first: Vector2,
    second: Vector2
) -> bool:
    for road in map_data.get_road_centers():
        if (
            absf(first.x - road) < EPSILON
            and absf(second.x - road) < EPSILON
        ):
            return true

        if (
            absf(first.y - road) < EPSILON
            and absf(second.y - road) < EPSILON
        ):
            return true

    return false


func create_road_points() -> PackedVector2Array:
    var points := map_data.get_intersections()
    var extent := map_data.extent

    for road in map_data.get_road_centers():
        points.append(Vector2(road, -extent))
        points.append(Vector2(road, extent))
        points.append(Vector2(-extent, road))
        points.append(Vector2(extent, road))

    return points


func calculate_road_route(
    origin: Vector2,
    destination: Vector2
) -> PackedVector2Array:
    if not origin.is_finite():
        return PackedVector2Array()

    if not destination.is_finite():
        return PackedVector2Array()

    var start := map_data.project_to_road(origin)
    var finish := map_data.project_to_road(destination)

    if start.distance_to(finish) < EPSILON:
        return PackedVector2Array([start])

    var points := create_road_points()

    var start_id := add_unique_point(points, start)
    var finish_id := add_unique_point(points, finish)

    var graph := AStar2D.new()

    for i in range(points.size()):
        graph.add_point(i, points[i])

    for first in range(points.size()):
        for second in range(first + 1, points.size()):
            if shares_road(points[first], points[second]):
                graph.connect_points(
                    first,
                    second,
                    true
                )

    return graph.get_point_path(
        start_id,
        finish_id
    )


func calculate_drone_route(
    origin: Vector2,
    destination: Vector2
) -> PackedVector2Array:
    if not origin.is_finite():
        return PackedVector2Array()

    if not destination.is_finite():
        return PackedVector2Array()

    if origin.distance_to(destination) < EPSILON:
        return PackedVector2Array([origin])

    return PackedVector2Array([
        origin,
        destination
    ])


func get_route_distance(
    route: PackedVector2Array
) -> float:
    var distance: float = 0.0

    for i in range(1, route.size()):
        distance += route[i - 1].distance_to(
            route[i]
        )

    return distance


func get_direct_distance(
    origin: Vector2,
    destination: Vector2
) -> float:
    return origin.distance_to(destination)


func calculate_world_route(
    origin: Vector3,
    destination: Vector3,
    drone_mode: bool = false
) -> PackedVector2Array:
    var start := map_data.world_to_map(origin)
    var finish := map_data.world_to_map(destination)

    if drone_mode:
        return calculate_drone_route(
            start,
            finish
        )

    return calculate_road_route(
        start,
        finish
    )
