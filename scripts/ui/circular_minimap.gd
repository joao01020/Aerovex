extends Control

const Minimap = preload(
    "res://scripts/ui/minimap.gd"
)

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const MASK_SHADER = preload(
    "res://shaders/minimap_mask.gdshader"
)

@export var directional_minimap: bool = true

var renderer: Minimap
var map_texture: TextureRect
var north_indicator: Label
var map_viewport: SubViewport

var distance_label: Label
var home_distance_label: Label


func initialize(city_map: CityMapData) -> void:
    custom_minimum_size = Vector2(180, 180)
    size = Vector2(180, 180)

    mouse_filter = Control.MOUSE_FILTER_IGNORE

    map_viewport = SubViewport.new()
    map_viewport.size = Vector2i(180, 180)
    map_viewport.disable_3d = true
    map_viewport.transparent_bg = true

    map_viewport.render_target_update_mode = (
        SubViewport.UPDATE_DISABLED
    )

    add_child(map_viewport)

    renderer = Minimap.new()
    renderer.keep_map_symbols_upright = directional_minimap
    map_viewport.add_child(renderer)

    renderer.redraw_requested.connect(_request_map_frame)
    renderer.initialize(city_map)

    var texture := TextureRect.new()
    map_texture = texture

    texture.texture = map_viewport.get_texture()
    texture.mouse_filter = Control.MOUSE_FILTER_IGNORE

    texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

    texture.size = Vector2(180, 180)
    texture.pivot_offset = texture.size * 0.5

    var shader_material := ShaderMaterial.new()
    shader_material.shader = MASK_SHADER

    texture.material = shader_material

    add_child(texture)

    var north := Label.new()
    north_indicator = north
    north.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

    north.text = "N"
    north.position = Vector2(80, 2)
    north.size = Vector2(20, 20)

    north.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    north.mouse_filter = Control.MOUSE_FILTER_IGNORE

    add_child(north)

    distance_label = Label.new()

    distance_label.position = Vector2(40, 151)
    distance_label.size = Vector2(100, 22)

    distance_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    distance_label.add_theme_font_size_override(
        "font_size", 13
    )

    distance_label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    add_child(distance_label)

    home_distance_label = Label.new()

    home_distance_label.position = Vector2(15, 180)
    home_distance_label.size = Vector2(150, 20)

    home_distance_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    home_distance_label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    home_distance_label.add_theme_font_size_override(
        "font_size", 12
    )

    home_distance_label.add_theme_color_override(
        "font_color", Color("#7fffd0")
    )

    add_child(home_distance_label)

    visibility_changed.connect(update_rendering)

    update_rendering()


func update_rendering() -> void:
    if map_viewport == null:
        return

    var visible_now := is_visible_in_tree()

    if renderer != null:
        renderer.set_rendering_active(visible_now)

    if visible_now:
        _request_map_frame()
    else:
        map_viewport.render_target_update_mode = (
            SubViewport.UPDATE_DISABLED
        )


func _request_map_frame() -> void:
    if map_viewport == null or not is_visible_in_tree():
        return

    map_viewport.render_target_update_mode = (
        SubViewport.UPDATE_ONCE
    )


func set_tracking(
    world_position: Vector3,
    heading: float
) -> void:
    if not world_position.is_finite() or not is_finite(heading):
        return
    renderer.set_tracking(
        world_position,
        heading
    )
    _update_directional_view(heading)


func set_destination(
    world_position: Vector3
) -> void:
    renderer.set_destination(world_position)


func set_route(
    new_route: PackedVector2Array
) -> void:
    renderer.set_route(new_route)


func set_distance(distance: float) -> void:
    if not is_finite(distance):
        distance_label.text = "-- m"
        return

    distance_label.text = (
        "%d m" % roundi(maxf(0.0, distance))
    )


func clear_destination() -> void:
    renderer.clear_destination()
    distance_label.text = ""


func set_home_position(world_position: Vector3) -> void:
    renderer.set_home_position(world_position)


func set_home_distance(distance: float) -> void:
    if not is_finite(distance):
        return

    home_distance_label.text = (
        "Casa: %d m" % roundi(maxf(0.0, distance))
    )



func set_surveillance(
    cameras: Array[Dictionary],
    altitude: float
) -> void:
    renderer.set_surveillance(cameras, altitude)

func _update_directional_view(heading: float) -> void:
    var angle := -heading if directional_minimap else 0.0
    if not is_equal_approx(map_texture.rotation, angle):
        map_texture.rotation = angle
    # North moves along the rim while the label itself stays readable.
    var center := map_texture.size * 0.5
    var north_center := center + Vector2(0.0, -76.0).rotated(angle)
    north_indicator.position = north_center - north_indicator.size * 0.5
    # Keep the compass clear of the destination-distance text at the bottom.
    var near_distance := north_center.y > 145.0 and absf(north_center.x - center.x) < 62.0
    distance_label.position.y = 126.0 if near_distance else 151.0
