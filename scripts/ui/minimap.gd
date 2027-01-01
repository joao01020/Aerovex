extends Control

signal redraw_requested

const InteractiveLocationCatalog = preload("res://scripts/investigations/interactive_location_catalog.gd")
const InvestigationFingerprint = preload("res://assets/ui/investigation_fingerprint.png")
var interactive_locations: Array[Dictionary] = []
const InvestigationMarkerState = preload("res://scripts/investigations/investigation_marker_state.gd")
var _investigation_animation_timer: Timer
var _investigation_animation_started_at: int = 0

var rendering_active := true
var surveillance_pulse_active := false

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
const SAFE_RADIUS: float = 84.0
const MARKER_MARGIN: float = 14.0

const MapSurfaceCache = preload(
    "res://scripts/navigation/map_surface_cache.gd"
)

var surface_cache := MapSurfaceCache.new()

var map_data: CityMapData

var player_position := Vector2.ZERO
var player_heading: float = 0.0
var keep_map_symbols_upright: bool = false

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
    set_process(false)


func initialize(city_map: CityMapData) -> void:
    map_data = city_map
    interactive_locations = InteractiveLocationCatalog.load_locations()
    _setup_investigation_animation()

    block_rects = map_data.get_blocks()
    road_rects = map_data.get_road_rects()

    if not map_data.world_surfaces.is_empty():
        remove_legacy_residential_grid()

    _build_layered_surface_cache()

    _invalidate_map()



func _build_layered_surface_cache() -> void:
    var surfaces: Array[Dictionary] = []
    surfaces.append_array(map_data.world_surfaces)

    var road_color := ROAD_COLOR

    for surface in surfaces:
        if str(surface.get("name", "")) == "ResidentialRoadSurface":
            road_color = surface["color"]
            break

    var triangles := PackedVector2Array()

    for road in road_rects:
        if not road.has_area():
            continue

        var a := road.position
        var b := Vector2(road.end.x, road.position.y)
        var c := road.end
        var d := Vector2(road.position.x, road.end.y)

        triangles.append_array(
            PackedVector2Array([a, b, c, a, c, d])
        )

    if not triangles.is_empty():
        surfaces.append({
            "name": "CentralRoadGrid",
            "triangles": triangles,
            "color": road_color,
            "layer": 20
        })

    surface_cache.build(surfaces)

    print(
        "[Minimap] Central road segments: ",
        road_rects.size(),
        " | Cached layers: ",
        surface_cache.meshes.size()
    )


func set_tracking(
    world_position: Vector3,
    heading: float
) -> void:
    if not world_position.is_finite():
        return

    if not is_finite(heading):
        return

    var next_position := Vector2(
        world_position.x,
        world_position.z
    )

    if player_position == next_position and player_heading == heading:
        return

    player_position = next_position
    player_heading = heading

    _invalidate_map()


func set_destination(
    world_position: Vector3
) -> void:
    if not world_position.is_finite():
        return

    var next_destination := Vector2(
        world_position.x,
        world_position.z
    )

    if has_destination and destination == next_destination:
        return

    destination = next_destination
    has_destination = true

    _invalidate_map()


func clear_destination() -> void:
    if not has_destination and route.is_empty():
        return

    has_destination = false
    route.clear()

    _invalidate_map()


func set_route(
    new_route: PackedVector2Array
) -> void:
    if route == new_route:
        return

    route = new_route.duplicate()

    _invalidate_map()


func set_view_radius(value: float) -> void:
    if not is_finite(value):
        return

    var next_radius := clampf(value, 20.0, 250.0)

    if view_radius == next_radius:
        return

    view_radius = next_radius

    _invalidate_map()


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

    draw_terrain()
    draw_city()
    draw_subway_marker()
    draw_surveillance()
    draw_route()
    draw_interactive_locations()
    draw_viela_marker()
    draw_home_marker()
    draw_destination()
    draw_player()
    draw_border()


func draw_city() -> void:
    var visible_area := Rect2(
        Vector2.ZERO,
        Vector2.ONE * MAP_SIZE
    )

    for block in block_rects:
        var screen_rect := world_rect_to_screen(block)

        if screen_rect.intersects(visible_area):
            draw_rect(screen_rect, BLOCK_COLOR)

    draw_world_surfaces(visible_area)


func draw_world_surfaces(_visible_area: Rect2) -> void:
    var scale_value := get_map_scale()

    var pose := Transform2D(
        Vector2(scale_value, 0.0),
        Vector2(0.0, scale_value),
        Vector2.ONE * MAP_RADIUS - player_position * scale_value
    )

    for entry in surface_cache.meshes:
        draw_mesh(
            entry["mesh"],
            null,
            pose,
            entry["color"]
        )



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


const MARKER_OVERLAP_DISTANCE: float = 25.0

var home_destination_priority: bool = false


func set_home_destination_priority(value: bool) -> void:
    if home_destination_priority == value:
        return

    home_destination_priority = value
    _invalidate_map()


func get_clamped_marker_position(
    world_position: Vector2
) -> Vector2:
    var center := Vector2.ONE * MAP_RADIUS
    var marker := world_to_screen(world_position)
    var offset := marker - center
    var limit := SAFE_RADIUS - MARKER_MARGIN

    if offset.length() > limit:
        marker = center + offset.normalized() * limit

    return marker


func markers_overlap(
    first: Vector2,
    second: Vector2
) -> bool:
    return first.distance_to(second) < MARKER_OVERLAP_DISTANCE


func should_draw_home_marker() -> bool:
    if home_marker == null:
        return false

    if not has_destination:
        return true

    if home_destination_priority:
        return true

    var home_screen := get_clamped_marker_position(
        Vector2(
            home_marker.position.x,
            home_marker.position.z
        )
    )

    var destination_screen := get_clamped_marker_position(
        destination
    )

    return not markers_overlap(
        home_screen,
        destination_screen
    )


func should_draw_destination_marker() -> bool:
    if not has_destination:
        return false

    if not home_destination_priority or home_marker == null:
        return true

    var home_screen := get_clamped_marker_position(
        Vector2(
            home_marker.position.x,
            home_marker.position.z
        )
    )

    var destination_screen := get_clamped_marker_position(
        destination
    )

    return not markers_overlap(
        home_screen,
        destination_screen
    )


func draw_destination() -> void:
    if not should_draw_destination_marker():
        return

    var center := Vector2.ONE * MAP_RADIUS

    var marker := world_to_screen(destination)

    var offset := marker - center

    if offset.length() > SAFE_RADIUS - MARKER_MARGIN:
        marker = (
            center
            + offset.normalized()
            * (SAFE_RADIUS - MARKER_MARGIN)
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

    var shadow := PackedVector2Array()

    for point in arrow:
        shadow.append(point + Vector2(0, 2))

    draw_colored_polygon(
        shadow,
        Color(0.0, 0.0, 0.0, 0.45)
    )

    draw_colored_polygon(arrow, Color.WHITE)

    var outline := arrow.duplicate()
    outline.append(arrow[0])

    draw_polyline(
        outline,
        Color("#151515"),
        2.5,
        true
    )


func draw_border() -> void:
    draw_arc(
        Vector2.ONE * MAP_RADIUS,
        SAFE_RADIUS + 1.5,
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

    if home_marker != null and home_marker.position == world_position:
        return

    home_marker = MapMarker.new(
        "player_residence",
        "Casa",
        world_position,
        MapMarker.Type.RESIDENCE,
        Color("#7fffd0"),
        true
    )

    _invalidate_map()


func draw_home_marker() -> void:
    if _story_overlaps_home_marker():
        return
    if not should_draw_home_marker():
        return

    var center := Vector2.ONE * MAP_RADIUS

    var marker := world_to_screen(
        Vector2(
            home_marker.position.x,
            home_marker.position.z
        )
    )

    var offset := marker - center
    var outside := offset.length() > SAFE_RADIUS - MARKER_MARGIN

    if outside:
        marker = center + offset.normalized() * (
            SAFE_RADIUS - MARKER_MARGIN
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

    _begin_upright_map_symbol(marker)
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
    _end_upright_map_symbol()


var surveillance_cameras: Array[Dictionary] = []
var surveillance_altitude: float = 0.0


func set_surveillance(
    cameras: Array[Dictionary],
    altitude: float
) -> void:
    var cameras_changed := surveillance_cameras != cameras
    var altitude_changed := false

    if not cameras_changed:
        for camera in cameras:
            if not bool(camera["powered"]):
                continue

            var limit := float(camera["max_altitude"])

            if (surveillance_altitude > limit) != (altitude > limit):
                altitude_changed = true
                break

    surveillance_altitude = altitude

    if cameras_changed:
        surveillance_cameras = cameras.duplicate(true)

        surveillance_pulse_active = false

        for camera in surveillance_cameras:
            if float(camera.get("exposure_ratio", 0.0)) > 0.0:
                surveillance_pulse_active = true
                break

        set_process(
            rendering_active and surveillance_pulse_active
        )

    if cameras_changed or altitude_changed:
        _invalidate_map()


func draw_surveillance() -> void:
    for camera in surveillance_cameras:
        var position: Vector3 = camera["position"]
        var direction: Vector3 = camera["direction"]

        var origin := world_to_screen(
            Vector2(position.x, position.z)
        )

        var forward := Vector2(
            direction.x,
            direction.z
        ).normalized()

        if forward.is_zero_approx():
            continue

        var radius: float = (
            camera["detection_range"] * get_map_scale()
        )

        var half_angle := deg_to_rad(
            float(camera["field_of_view"]) / 2.0
        )

        var safe: bool = (
            surveillance_altitude > camera["max_altitude"]
            or not camera["powered"]
        )

        var color := Color("#ef4444")

        if safe:
            color = Color("#94a3b8")

        var exposure: float = float(
            camera.get("exposure_ratio", 0.0)
        )

        var cone_alpha := 0.24
        var outline_alpha := 0.8

        if exposure > 0.0:
            var frequency := 2.0

            if exposure >= 1.0:
                frequency = 3.0
                color = Color("#ef4444")
            else:
                color = Color("#fbbf24")

            var time := (
                float(Time.get_ticks_msec()) / 1000.0
            )

            var pulse := (
                sin(time * TAU * frequency) + 1.0
            ) * 0.5

            cone_alpha = lerpf(0.10, 0.55, pulse)
            outline_alpha = lerpf(0.35, 1.0, pulse)

            if is_marker_visible(origin, 15.0):
                draw_surveillance_pulse(
                    origin, pulse, color, outline_alpha
                )

        var polygon := PackedVector2Array()
        polygon.append(origin)

        for index in range(25):
            var angle := lerpf(
                -half_angle,
                half_angle,
                float(index) / 24.0
            )

            polygon.append(
                origin + forward.rotated(angle) * radius
            )

        draw_colored_polygon(
            polygon,
            Color(color, cone_alpha)
        )

        polygon.append(origin)

        draw_polyline(
            polygon,
            Color(color, outline_alpha),
            1.0,
            true
        )

        if is_marker_visible(origin, 10.0):
            draw_camera_icon(
                origin, forward, Color(color, outline_alpha)
            )


func draw_camera_icon(
    origin: Vector2,
    forward: Vector2,
    color: Color
) -> void:
    var angle := forward.angle()

    var body := PackedVector2Array([
        Vector2(-5, -3),
        Vector2(2, -3),
        Vector2(2, 3),
        Vector2(-5, 3)
    ])

    var lens := PackedVector2Array([
        Vector2(2, -2),
        Vector2(6, -4),
        Vector2(6, 4),
        Vector2(2, 2)
    ])

    for index in range(body.size()):
        body[index] = origin + body[index].rotated(angle)

    for index in range(lens.size()):
        lens[index] = origin + lens[index].rotated(angle)

    draw_circle(
        origin,
        8.0,
        Color("#14202a")
    )

    draw_colored_polygon(body, color)
    draw_colored_polygon(lens, color)


func draw_terrain() -> void:
    if map_data.terrain_map_texture == null:
        return

    draw_texture_rect(
        map_data.terrain_map_texture,
        world_rect_to_screen(map_data.terrain_map_bounds),
        false
    )


func draw_subway_marker() -> void:
    var layout = preload(
        "res://scripts/environment/subway/subway_layout.gd"
    )

    var center := world_to_screen(
        layout.entrance_rect().get_center()
    )

    if center.distance_to(Vector2.ONE * MAP_RADIUS) > SAFE_RADIUS - MARKER_MARGIN:
        return

    var color := Color("#a6d7ff")

    draw_circle(center, 10.0, Color("#172b3d"))

    draw_arc(
        center,
        10.0,
        0.0,
        TAU,
        32,
        Color("#79b9ed"),
        1.2,
        true
    )

    _begin_upright_map_symbol(center)
    draw_train_station_symbol(center, color)
    _end_upright_map_symbol()

func remove_legacy_residential_grid() -> void:
    var residential_area := Rect2(
        Vector2(22.0, -50.0),
        Vector2(64.0, 100.0)
    )

    var updated_roads: Array[Rect2] = []
    var updated_blocks: Array[Rect2] = []

    for road in road_rects:
        updated_roads.append_array(
            subtract_map_area(road, residential_area)
        )

    for block in block_rects:
        updated_blocks.append_array(
            subtract_map_area(block, residential_area)
        )

    road_rects = updated_roads
    block_rects = updated_blocks


func subtract_map_area(
    area: Rect2,
    removed: Rect2
) -> Array[Rect2]:
    var result: Array[Rect2] = []
    var overlap := area.intersection(removed)

    if not overlap.has_area():
        result.append(area)
        return result

    var candidates: Array[Rect2] = [
        Rect2(
            area.position,
            Vector2(area.size.x, overlap.position.y - area.position.y)
        ),
        Rect2(
            Vector2(area.position.x, overlap.end.y),
            Vector2(area.size.x, area.end.y - overlap.end.y)
        ),
        Rect2(
            Vector2(area.position.x, overlap.position.y),
            Vector2(
                overlap.position.x - area.position.x,
                overlap.size.y
            )
        ),
        Rect2(
            Vector2(overlap.end.x, overlap.position.y),
            Vector2(
                area.end.x - overlap.end.x,
                overlap.size.y
            )
        )
    ]

    for candidate in candidates:
        if candidate.has_area():
            result.append(candidate)

    return result


func is_marker_visible(
    position_value: Vector2,
    radius: float
) -> bool:
    var center := Vector2.ONE * MAP_RADIUS

    return position_value.distance_to(center) <= (
        SAFE_RADIUS - radius
    )


func draw_surveillance_pulse(
    origin: Vector2,
    pulse: float,
    color: Color,
    outline_alpha: float
) -> void:
    draw_arc(
        origin,
        lerpf(9.0, 13.0, pulse),
        0.0,
        TAU,
        24,
        Color(color, outline_alpha),
        2.0,
        true
    )


func _invalidate_map() -> void:
    _sync_investigation_animation()
    if not rendering_active:
        return

    queue_redraw()
    redraw_requested.emit()


func set_rendering_active(value: bool) -> void:
    if rendering_active == value:
        return

    rendering_active = value
    _sync_investigation_animation()

    set_process(
        rendering_active and surveillance_pulse_active
    )

    if rendering_active:
        _invalidate_map()


func _process(_delta: float) -> void:
    # Preserve animated surveillance alerts when necessary.
    if rendering_active and surveillance_pulse_active:
        _invalidate_map()


func draw_train_station_symbol(
    center: Vector2,
    color: Color
) -> void:
    draw_multiline(
        PackedVector2Array([
            center + Vector2(-5, 4),
            center + Vector2(-5, -4),
            center + Vector2(-5, -4),
            center + Vector2(-3, -6),
            center + Vector2(-3, -6),
            center + Vector2(3, -6),
            center + Vector2(3, -6),
            center + Vector2(5, -4),
            center + Vector2(5, -4),
            center + Vector2(5, 4),
            center + Vector2(5, 4),
            center + Vector2(-5, 4),
            center + Vector2(-3, -3),
            center + Vector2(3, -3),
            center + Vector2(-3, -3),
            center + Vector2(-3, -0.5),
            center + Vector2(3, -3),
            center + Vector2(3, -0.5),
            center + Vector2(-3, -0.5),
            center + Vector2(3, -0.5),
            center + Vector2(-3, 2),
            center + Vector2(-2, 2),
            center + Vector2(2, 2),
            center + Vector2(3, 2),
            center + Vector2(-3, 4),
            center + Vector2(-5, 7),
            center + Vector2(3, 4),
            center + Vector2(5, 7),
            center + Vector2(-4, 6),
            center + Vector2(4, 6),
        ]),
        color,
        1.3,
        true
    )


func draw_interactive_locations() -> void:
    var occupied: Array[Vector2] = []
    for location in interactive_locations:
        var point: Vector3 = location["map_position"]
        var marker := world_to_screen(Vector2(point.x, point.z))
        if not _story_marker_visible(marker):
            continue
        var coincides := false
        for drawn in occupied:
            if marker.distance_squared_to(drawn) < 22.0 * 22.0:
                coincides = true
                break
        if coincides:
            continue
        var id := str(location["id"])
        # Nogueira synchronized marker
        if id == "residence_a" and InvestigationMarkerState.is_finished(id):
            continue
        if InvestigationMarkerState.is_started(id) and (id != "residence_a" or InvestigationMarkerState.is_active(id)):
            if _story_marker_visible(marker, 18.0):
                occupied.append(marker)
                _draw_investigation_search(marker, InvestigationMarkerState.is_active(id))
            continue
        occupied.append(marker)
        # The player arrow stays readable when we reach the real point.
        if marker.distance_squared_to(Vector2.ONE * MAP_RADIUS) < 20.0 * 20.0:
            draw_arc(marker, 10.5, 0.0, TAU, 28, Color("#7fffd0"), 1.5, true)
            continue
        draw_circle(marker, 9.5, Color("#102820"), true, -1.0, true)
        draw_arc(marker, 9.5, 0.0, TAU, 28, Color("#7fffd0"), 1.0, true)
        _begin_upright_map_symbol(marker)
        draw_texture_rect(InvestigationFingerprint, Rect2(marker - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), false)
        _end_upright_map_symbol()


func _story_marker_visible(marker: Vector2, margin: float = 12.0) -> bool:
    if not is_marker_visible(marker, margin):
        return false
    # Navigation destination takes precedence; no marker is relocated.
    if should_draw_destination_marker():
        var target := get_clamped_marker_position(destination)
        if marker.distance_squared_to(target) < 28.0 * 28.0:
            return false
    return true


func _story_overlaps_home_marker() -> bool:
    if home_marker == null:
        return false
    var home_screen := get_clamped_marker_position(Vector2(home_marker.position.x, home_marker.position.z))
    for location in interactive_locations:
        var point: Vector3 = location["map_position"]
        var marker := world_to_screen(Vector2(point.x, point.z))
        var marker_case_id := str(location["id"])
        if marker_case_id == "residence_a" and InvestigationMarkerState.is_finished(marker_case_id):
            continue
        var margin := 18.0 if InvestigationMarkerState.is_started(marker_case_id) and (marker_case_id != "residence_a" or InvestigationMarkerState.is_active(marker_case_id)) else 12.0
        if _story_marker_visible(marker, margin) and marker.distance_squared_to(home_screen) < 29.0 * 29.0:
            return true
    return false

func _on_investigation_marker_changed(_location_id: String) -> void:
    _invalidate_map()


func _setup_investigation_animation() -> void:
    if _investigation_animation_timer != null:
        return
    _investigation_animation_timer = Timer.new()
    _investigation_animation_timer.wait_time = 1.0 / 12.0
    _investigation_animation_timer.timeout.connect(_invalidate_map)
    add_child(_investigation_animation_timer)
    add_to_group("investigation_marker_renderers")
    _sync_investigation_animation()


func _sync_investigation_animation() -> void:
    if _investigation_animation_timer == null:
        return
    var animate := false
    if rendering_active:
        for location in interactive_locations:
            if not InvestigationMarkerState.is_active(str(location["id"])):
                continue
            var point: Vector3 = location["map_position"]
            var marker := world_to_screen(Vector2(point.x, point.z))
            if _story_marker_visible(marker, 18.0):
                animate = true
                break
    if animate and _investigation_animation_timer.is_stopped():
        _investigation_animation_started_at = Time.get_ticks_msec()
        _investigation_animation_timer.start()
    elif not animate and not _investigation_animation_timer.is_stopped():
        _investigation_animation_timer.stop()


func _draw_investigation_search(marker: Vector2, animate: bool) -> void:
    # Solid lens and thick, rounded handle; a bright sweep travels around the rim.
    _begin_upright_map_symbol(marker)
    var color := Color("#7fffd0")
    var ring_color := Color(color, 0.55) if animate else color
    draw_arc(marker, 10.0, 0.0, TAU, 36, ring_color, 2.4, true)
    var direction := Vector2(0.62, 0.78).normalized()
    var end := marker + direction * 16.0
    draw_line(marker + direction * 9.2, end, color, 3.6, true)
    draw_circle(end, 1.8, color, true, -1.0, true)
    if animate:
        var phase := fposmod(float(Time.get_ticks_msec() - _investigation_animation_started_at) * 0.001, 1.8) / 1.8
        var angle := phase * TAU
        draw_arc(marker, 10.0, angle, angle + TAU * 0.28, 18, color, 2.7, true)
    _end_upright_map_symbol()

# Counter-rotate symbols about their existing map position, not the world.
func _begin_upright_map_symbol(center: Vector2) -> void:
    if keep_map_symbols_upright:
        draw_set_transform(center - center.rotated(player_heading), player_heading)


func _end_upright_map_symbol() -> void:
    if keep_map_symbols_upright:
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Permanent landmark: world X/Z, not an investigation or mission destination.
const VIELA_WORLD_POSITION := Vector3(0.069, 0.224, 30.687)
const VIELA_ICON_COLOR := Color("#b797ff")


func draw_viela_marker() -> void:
    var marker := world_to_screen(Vector2(VIELA_WORLD_POSITION.x, VIELA_WORLD_POSITION.z))
    # No clamping to the border: the icon never represents a false position.
    if not is_marker_visible(marker, 12.0):
        return

    # Mission destinations and existing investigation markers take priority.
    if should_draw_destination_marker():
        var target := get_clamped_marker_position(destination)
        if marker.distance_squared_to(target) < 28.0 * 28.0:
            return
    for location in interactive_locations:
        var point: Vector3 = location["map_position"]
        var other := world_to_screen(Vector2(point.x, point.z))
        var marker_case_id := str(location["id"])
        if marker_case_id == "residence_a" and InvestigationMarkerState.is_finished(marker_case_id):
            continue
        var margin := 18.0 if InvestigationMarkerState.is_started(marker_case_id) and (marker_case_id != "residence_a" or InvestigationMarkerState.is_active(marker_case_id)) else 12.0
        if _story_marker_visible(other, margin) and marker.distance_squared_to(other) < 26.0 * 26.0:
            return

    if home_marker != null and should_draw_home_marker() and not _story_overlaps_home_marker():
        var home_screen := get_clamped_marker_position(Vector2(home_marker.position.x, home_marker.position.z))
        if marker.distance_squared_to(home_screen) < 24.0 * 24.0:
            return

    var layout = preload("res://scripts/environment/subway/subway_layout.gd")
    var subway := world_to_screen(layout.entrance_rect().get_center())
    if is_marker_visible(subway, MARKER_MARGIN) and marker.distance_squared_to(subway) < 23.0 * 23.0:
        return

    # Close to the player arrow, use a slim outline rather than covering it.
    if marker.distance_squared_to(Vector2.ONE * MAP_RADIUS) < 18.0 * 18.0:
        draw_arc(marker, 10.5, 0.0, TAU, 28, VIELA_ICON_COLOR, 1.6, true)
        return

    draw_circle(marker, 10.5, Color("#241a38"), true, -1.0, true)
    draw_arc(marker, 10.5, 0.0, TAU, 28, VIELA_ICON_COLOR, 1.4, true)
    # Keep the musical symbol upright using the directional minimap's helper.
    _begin_upright_map_symbol(marker)
    var left := marker + Vector2(-4.0, 3.0)
    var right := marker + Vector2(3.0, 1.5)
    draw_circle(left, 2.5, VIELA_ICON_COLOR, true, -1.0, true)
    draw_circle(right, 2.5, VIELA_ICON_COLOR, true, -1.0, true)
    draw_line(left + Vector2(2.0, 0.0), marker + Vector2(-2.0, -5.0), VIELA_ICON_COLOR, 1.8, true)
    draw_line(right + Vector2(2.0, 0.0), marker + Vector2(5.0, -6.5), VIELA_ICON_COLOR, 1.8, true)
    draw_line(marker + Vector2(-2.0, -5.0), marker + Vector2(5.0, -6.5), VIELA_ICON_COLOR, 2.1, true)
    _end_upright_map_symbol()
