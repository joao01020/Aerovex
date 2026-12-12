extends RefCounted

var blocks: int
var block_size: float
var road_width: float
var spacing: float
var extent: float


func _init(
    block_count: int = 5,
    block_dimension: float = 28.0,
    road_dimension: float = 8.0
) -> void:
    blocks = maxi(2, block_count)
    block_size = maxf(1.0, block_dimension)
    road_width = maxf(1.0, road_dimension)

    spacing = block_size + road_width

    extent = (
        float(blocks - 1) / 2.0
        * spacing
        + block_size / 2.0
    )


func world_to_map(position: Vector3) -> Vector2:
    return Vector2(position.x, position.z)


func map_to_world(
    position: Vector2,
    height: float = 0.0
) -> Vector3:
    return Vector3(
        position.x,
        height,
        position.y
    )


func get_city_size() -> float:
    return extent * 2.0


func get_city_bounds() -> Rect2:
    return Rect2(
        Vector2(-extent, -extent),
        Vector2.ONE * get_city_size()
    )


func get_block_center(x: int, z: int) -> Vector2:
    var center := float(blocks - 1) / 2.0

    return Vector2(
        (float(x) - center) * spacing,
        (float(z) - center) * spacing
    )


func get_block_rect(x: int, z: int) -> Rect2:
    var center := get_block_center(x, z)

    return Rect2(
        center - Vector2.ONE * block_size / 2.0,
        Vector2.ONE * block_size
    )


func get_blocks() -> Array[Rect2]:
    var result: Array[Rect2] = []

    for x in range(blocks):
        for z in range(blocks):
            result.append(get_block_rect(x, z))

    return result


func get_road_centers() -> PackedFloat32Array:
    var result := PackedFloat32Array()

    var center := float(blocks - 1) / 2.0

    for i in range(blocks - 1):
        result.append(
            (float(i) - center + 0.5)
            * spacing
        )

    return result


func get_intersections() -> PackedVector2Array:
    var result := PackedVector2Array()
    var roads := get_road_centers()

    for x in roads:
        for z in roads:
            result.append(Vector2(x, z))

    return result


func get_road_rects() -> Array[Rect2]:
    var result: Array[Rect2] = []

    for road in get_road_centers():
        result.append(
            Rect2(
                Vector2(
                    road - road_width / 2.0,
                    -extent
                ),
                Vector2(
                    road_width,
                    get_city_size()
                )
            )
        )

        result.append(
            Rect2(
                Vector2(
                    -extent,
                    road - road_width / 2.0
                ),
                Vector2(
                    get_city_size(),
                    road_width
                )
            )
        )

    return result


func is_inside_city(position: Vector2) -> bool:
    return (
        absf(position.x) <= extent
        and absf(position.y) <= extent
    )


func is_on_road(position: Vector2) -> bool:
    if not is_inside_city(position):
        return false

    for road in get_road_centers():
        if absf(position.x - road) <= road_width / 2.0:
            return true

        if absf(position.y - road) <= road_width / 2.0:
            return true

    return false


func get_nearest_intersection(
    position: Vector2
) -> Vector2:
    var nearest := Vector2.ZERO
    var best_distance: float = INF

    for intersection in get_intersections():
        var distance := position.distance_squared_to(
            intersection
        )

        if distance < best_distance:
            best_distance = distance
            nearest = intersection

    return nearest


func project_to_road(position: Vector2) -> Vector2:
    var bounded := position.clamp(
        Vector2.ONE * -extent,
        Vector2.ONE * extent
    )

    var nearest := Vector2.ZERO
    var best_distance: float = INF

    for road in get_road_centers():
        var vertical := Vector2(road, bounded.y)
        var horizontal := Vector2(bounded.x, road)

        for candidate in [vertical, horizontal]:
            var distance: float = (
                position.distance_squared_to(candidate)
            )

            if distance < best_distance:
                best_distance = distance
                nearest = candidate

    return nearest


var world_surfaces: Array[Dictionary] = []

var terrain_map_texture: Texture2D
var terrain_map_bounds := Rect2()
