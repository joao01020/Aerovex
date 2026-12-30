extends Control

const MapStyle = preload(
    "res://scripts/navigation/map_style.gd"
)


const MapPointsOfInterest = preload(
    "res://scripts/navigation/map_points_of_interest.gd"
)

var points_of_interest := MapPointsOfInterest.get_points()
var hovered_interest: Dictionary = {}

signal destination_selected(position: Vector2)
signal destination_removed
signal close_requested

const BACKGROUND := MapStyle.BACKGROUND
const GPS_COLOR := MapStyle.GPS

var map_data
var surface_cache
var waypoint_manager

var map_center := Vector2.ZERO
var player_position := Vector2.ZERO
var player_heading := 0.0

var zoom := 1.0
var dragging := false

var distance_label: Label


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP

    var toolbar := HBoxContainer.new()
    add_child(toolbar)
    toolbar.position = Vector2(24, 20)

    var heading := Label.new()
    heading.text = "MAPA DO MUNDO"
    heading.add_theme_font_size_override("font_size", 22)
    toolbar.add_child(heading)

    var center_button := Button.new()
    center_button.text = "Centralizar"
    toolbar.add_child(center_button)
    center_button.pressed.connect(center_on_player)

    var remove_button := Button.new()
    remove_button.text = "Remover destino"
    toolbar.add_child(remove_button)
    remove_button.pressed.connect(
        func(): destination_removed.emit()
    )

    var close_button := Button.new()
    close_button.text = "Fechar [F1]"
    toolbar.add_child(close_button)
    close_button.pressed.connect(
        func(): close_requested.emit()
    )

    distance_label = Label.new()
    add_child(distance_label)
    distance_label.position = Vector2(24, 65)

    var instructions := Label.new()
    add_child(instructions)

    instructions.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )

    instructions.offset_left = 24
    instructions.offset_top = -38

    instructions.text = (
        "Clique: marcar | Duplo clique: remover | "
        + "Segure o scroll: mover mapa | "
        + "Scroll: zoom"
    )

    instructions.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hide()


func initialize(data, cache, manager) -> void:
    map_data = data
    surface_cache = cache
    waypoint_manager = manager


func open_map() -> void:
    zoom = 1.0
    dragging = false
    map_center = map_data.terrain_map_bounds.get_center()
    show()
    queue_redraw()


func center_on_player() -> void:
    map_center = player_position
    queue_redraw()


func get_map_scale() -> float:
    var bounds: Rect2 = map_data.terrain_map_bounds

    if not bounds.has_area():
        bounds = map_data.get_city_bounds()

    return minf(
        size.x / bounds.size.x,
        maxf(1.0, size.y - 120.0) / bounds.size.y
    ) * zoom


func world_to_screen(point: Vector2) -> Vector2:
    return (
        size * 0.5
        + (point - map_center) * get_map_scale()
    )


func screen_to_world(point: Vector2) -> Vector2:
    return (
        map_center
        + (point - size * 0.5) / get_map_scale()
    )


func update_tracking(
    position_value: Vector3,
    heading: float
) -> void:
    player_position = Vector2(
        position_value.x,
        position_value.z
    )

    player_heading = heading

    if not visible:
        return

    if waypoint_manager.has_destination:
        distance_label.text = "Destino: %d m" % roundi(
            waypoint_manager.get_distance(player_position)
        )
    else:
        distance_label.text = "Nenhum destino marcado"

    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if map_data == null:
        return

    if event is InputEventMouseButton:
        match event.button_index:
            MOUSE_BUTTON_LEFT:
                if event.pressed:
                    if event.double_click:
                        destination_removed.emit()
                        queue_redraw()
                        accept_event()
                        return

                    var interest := find_interest(event.position)

                    if not interest.is_empty():
                        destination_selected.emit(interest["position"])
                        queue_redraw()
                        accept_event()
                        return

                    var point := screen_to_world(event.position)

                    var bounds: Rect2 = map_data.terrain_map_bounds

                    if not bounds.has_area():
                        bounds = map_data.get_city_bounds()

                    if bounds.has_point(point):
                        destination_selected.emit(point)
                        queue_redraw()

            MOUSE_BUTTON_MIDDLE:
                dragging = event.pressed

            MOUSE_BUTTON_WHEEL_UP:
                if event.pressed:
                    change_zoom(1.2, event.position)

            MOUSE_BUTTON_WHEEL_DOWN:
                if event.pressed:
                    change_zoom(1.0 / 1.2, event.position)

        accept_event()

    elif event is InputEventMouseMotion:
        if dragging:
            map_center -= event.relative / get_map_scale()
            hovered_interest = {}
        else:
            hovered_interest = find_interest(event.position)

        queue_redraw()
        accept_event()


func change_zoom(
    factor: float,
    mouse_position: Vector2
) -> void:
    var before := screen_to_world(mouse_position)

    zoom = clampf(zoom * factor, 1.0, 32.0)

    var after := screen_to_world(mouse_position)
    map_center += before - after

    queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)

    if map_data == null or surface_cache == null:
        return

    var scale_value := get_map_scale()

    if map_data.terrain_map_texture != null:
        var bounds: Rect2 = map_data.terrain_map_bounds

        draw_texture_rect(
            map_data.terrain_map_texture,
            Rect2(
                world_to_screen(bounds.position),
                bounds.size * scale_value
            ),
            false
        )

    var pose := Transform2D(
        Vector2(scale_value, 0.0),
        Vector2(0.0, scale_value),
        world_to_screen(Vector2.ZERO)
    )

    for entry in surface_cache.meshes:
        draw_mesh(
            entry["mesh"],
            null,
            pose,
            entry["color"]
        )

    draw_destination()
    draw_points_of_interest()
    draw_player()
    draw_interest_tooltip()


func find_interest(screen_position: Vector2) -> Dictionary:
    var nearest: Dictionary = {}
    var nearest_distance := 15.0

    for interest in points_of_interest:
        var center := world_to_screen(interest["position"])
        var distance := center.distance_to(screen_position)

        if distance < nearest_distance:
            nearest = interest
            nearest_distance = distance

    return nearest


func draw_points_of_interest() -> void:
    for interest in points_of_interest:
        var center := world_to_screen(interest["position"])
        var color: Color = interest["color"]

        draw_circle(center, 13.0, BACKGROUND, true, -1.0, true)

        draw_arc(
            center, 12.0, 0.0, TAU,
            32, color, 1.5, true
        )

        match interest["icon"]:
            "power":
                draw_colored_polygon(
                    PackedVector2Array([
                        center + Vector2(2, -9),
                        center + Vector2(-6, 2),
                        center + Vector2(-1, 2),
                        center + Vector2(-3, 9),
                        center + Vector2(7, -3),
                        center + Vector2(1, -3)
                    ]),
                    color
                )

            "subway":
                draw_train_station_symbol(center, color)


func draw_interest_tooltip() -> void:
    if hovered_interest.is_empty():
        return

    var center := world_to_screen(hovered_interest["position"])
    var font := ThemeDB.fallback_font

    var title: String = hovered_interest["name"]
    var category: String = hovered_interest["category"]

    var width := maxf(
        font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x,
        font.get_string_size(category, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
    ) + 24.0

    var origin := center + Vector2(20, -25)

    origin.x = clampf(origin.x, 8.0, maxf(8.0, size.x - width - 8.0))
    origin.y = clampf(origin.y, 8.0, maxf(8.0, size.y - 62.0))

    var panel := Rect2(origin, Vector2(width, 54))

    draw_rect(panel, Color("#191919"))
    draw_rect(panel, Color("#555555"), false, 1.0)

    draw_string(
        font, origin + Vector2(12, 21),
        title, HORIZONTAL_ALIGNMENT_LEFT,
        -1, 16, Color.WHITE
    )

    draw_string(
        font, origin + Vector2(12, 41),
        category, HORIZONTAL_ALIGNMENT_LEFT,
        -1, 12, Color("#aaaaaa")
    )


func draw_destination() -> void:
    if not waypoint_manager.has_destination:
        return

    var points := PackedVector2Array()

    for point in waypoint_manager.route:
        points.append(world_to_screen(point))

    if points.size() >= 2:
        draw_polyline(points, BACKGROUND, 7.0, true)
        draw_polyline(points, GPS_COLOR, 4.0, true)

    var center := world_to_screen(
        waypoint_manager.destination
    )

    draw_circle(center, 9.0, BACKGROUND)
    draw_circle(center, 6.0, GPS_COLOR)

    draw_arc(
        center, 13.0, 0.0, TAU,
        32, GPS_COLOR, 1.5, true
    )


func draw_player() -> void:
    var center := world_to_screen(player_position)

    var arrow := PackedVector2Array([
        Vector2(0, -10),
        Vector2(-7, 8),
        Vector2(0, 4),
        Vector2(7, 8)
    ])

    for i in range(arrow.size()):
        arrow[i] = center + arrow[i].rotated(player_heading)

    draw_circle(center, 12.0, BACKGROUND)
    draw_colored_polygon(arrow, Color.WHITE)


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
