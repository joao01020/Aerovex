extends Control

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const MapMarker = preload(
    "res://scripts/navigation/map_marker.gd"
)

var home_marker: MapMarker

const BACKGROUND_COLOR := Color("#14202a")
const BLOCK_COLOR := Color("#2b3b46")
const ROAD_COLOR := Color("#53636e")
const ROUTE_COLOR := Color("#71c9ae")
const BORDER_COLOR := Color("#71828e")

const MAP_SIZE: float = 180.0
const MAP_RADIUS: float = 90.0

var map_data: CityMapData

var player_position := Vector2.ZERO
var player_heading: float = 0.0

var destination := Vector2.ZERO
var has_destination: bool = false

var route := PackedVector2Array()

var view_radius: float = 60.0

var block_rects: Array[Rect2] = []
var road_rects: Array[Rect2] = []


func _ready() -> void:
    custom_minimum_size = Vector2.ONE * MAP_SIZE
    size = Vector2.ONE * MAP_SIZE

    mouse_filter = Control.MOUSE_FILTER_IGNORE

    clip_contents = true


func initialize(city_map: CityMapData) -> void:
    map_data = city_map

    block_rects = map_data.get_blocks()
    road_rects = map_data.get_road_rects()

    queue_redraw()


func set_tracking(
    world_position: Vector3,
    heading: float
) -> void:
    if not world_position.is_finite():
        return

    if not is_finite(heading):
        return

    player_position = Vector2(
        world_position.x,
        world_position.z
    )

    player_heading = heading

    queue_redraw()


func set_destination(
    world_position: Vector3
) -> void:
    if not world_position.is_finite():
        return

    destination = Vector2(
        world_position.x,
        world_position.z
    )

    has_destination = true

    queue_redraw()


func clear_destination() -> void:
    has_destination = false
    route.clear()

    queue_redraw()


func set_route(
    new_route: PackedVector2Array
) -> void:
    route = new_route.duplicate()

    queue_redraw()


func set_view_radius(value: float) -> void:
    if not is_finite(value):
        return

    view_radius = clampf(value, 20.0, 250.0)

    queue_redraw()


func get_map_scale() -> float:
    return MAP_RADIUS / view_radius


func world_to_screen(
    world_position: Vector2
) -> Vector2:
    return (
        Vector2.ONE * MAP_RADIUS
        + (world_position - player_position)
        * get_map_scale()
    )


func world_rect_to_screen(
    world_rect: Rect2
) -> Rect2:
    return Rect2(
        world_to_screen(world_rect.position),
        world_rect.size * get_map_scale()
    )


func _draw() -> void:
    draw_rect(
        Rect2(
            Vector2.ZERO,
            Vector2.ONE * MAP_SIZE
        ),
        BACKGROUND_COLOR
    )

    if map_data == null:
        return

    draw_city()
    draw_route()
    draw_destination()
    draw_home_marker()
    draw_player()
    draw_border()


func draw_city() -> void:
    var visible_area := Rect2(
        Vector2.ZERO,
        Vector2.ONE * MAP_SIZE
    )

    for road in road_rects:
        var screen_rect := world_rect_to_screen(road)

        if screen_rect.intersects(visible_area):
            draw_rect(screen_rect, ROAD_COLOR)

    for block in block_rects:
        var screen_rect := world_rect_to_screen(block)

        if screen_rect.intersects(visible_area):
            draw_rect(screen_rect, BLOCK_COLOR)


func draw_route() -> void:
    if route.size() < 2:
        return

    var screen_route := PackedVector2Array()

    for point in route:
        screen_route.append(
            world_to_screen(point)
        )

    draw_polyline(
        screen_route,
        ROUTE_COLOR,
        3.0,
        true
    )


func draw_destination() -> void:
    if not has_destination:
        return

    var center := Vector2.ONE * MAP_RADIUS

    var marker := world_to_screen(destination)

    var offset := marker - center

    if offset.length() > MAP_RADIUS - 12.0:
        marker = (
            center
            + offset.normalized()
            * (MAP_RADIUS - 12.0)
        )

    draw_circle(
        marker,
        10.0,
        Color(ROUTE_COLOR, 0.2),
        true,
        -1.0,
        true
    )

    var diamond := PackedVector2Array([
        marker + Vector2(0, -6),
        marker + Vector2(6, 0),
        marker + Vector2(0, 6),
        marker + Vector2(-6, 0)
    ])

    draw_colored_polygon(
        diamond,
        ROUTE_COLOR
    )


func draw_player() -> void:
    var center := Vector2.ONE * MAP_RADIUS

    var arrow := PackedVector2Array([
        Vector2(0, -10),
        Vector2(7, 8),
        Vector2(0, 4),
        Vector2(-7, 8)
    ])

    for i in range(arrow.size()):
        arrow[i] = (
            center
            + arrow[i].rotated(player_heading)
        )

    draw_colored_polygon(
        arrow,
        Color.WHITE
    )


func draw_border() -> void:
    draw_arc(
        Vector2.ONE * MAP_RADIUS,
        MAP_RADIUS - 3.5,
        0.0,
        TAU,
        96,
        BORDER_COLOR,
        1.5,
        true
    )


func set_home_position(world_position: Vector3) -> void:
    if not world_position.is_finite():
        return

    home_marker = MapMarker.new(
        "player_residence",
        "Casa",
        world_position,
        MapMarker.Type.RESIDENCE,
        Color("#7fffd0"),
        true
    )

    queue_redraw()


func draw_home_marker() -> void:
    if home_marker == null:
        return

    var center := Vector2.ONE * MAP_RADIUS

    var marker := world_to_screen(
        Vector2(
            home_marker.position.x,
            home_marker.position.z
        )
    )

    var offset := marker - center
    var outside := offset.length() > MAP_RADIUS - 16.0

    if outside:
        marker = center + offset.normalized() * (
            MAP_RADIUS - 16.0
        )

    var color := home_marker.color

    draw_circle(
        marker,
        11.0,
        Color("#102820"),
        true,
        -1.0,
        true
    )

    draw_arc(
        marker,
        11.0,
        0.0,
        TAU,
        32,
        color,
        1.2,
        true
    )

    var roof := PackedVector2Array([
        marker + Vector2(-7, -1),
        marker + Vector2(0, -7),
        marker + Vector2(7, -1)
    ])

    draw_polyline(roof, color, 1.8, true)

    var walls := PackedVector2Array([
        marker + Vector2(-5, -2),
        marker + Vector2(-5, 6),
        marker + Vector2(5, 6),
        marker + Vector2(5, -2)
    ])

    draw_polyline(walls, color, 1.5, true)

    draw_rect(
        Rect2(
            marker + Vector2(-2, 1),
            Vector2(4, 5)
        ),
        color,
        false,
        1.2
    )
