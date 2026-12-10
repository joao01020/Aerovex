extends SceneTree

const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const NavigationService = preload(
    "res://scripts/navigation/navigation_service.gd"
)

const CircularMinimap = preload(
    "res://scripts/ui/circular_minimap.gd"
)

var minimap: CircularMinimap
var navigation: NavigationService

var player_position := Vector3(29.5, 0, -6.5)
var destination := Vector3(-54, 0, -36)

var heading: float = 0.0


func _initialize() -> void:
    call_deferred("setup")


func setup() -> void:
    root.size = Vector2i(960, 540)

    var background := ColorRect.new()

    background.color = Color("#101820")
    background.size = Vector2(960, 540)

    root.add_child(background)

    var city_map := CityMapData.new()

    navigation = NavigationService.new(city_map)

    minimap = CircularMinimap.new()

    root.add_child(minimap)

    minimap.position = Vector2(24, 336)

    minimap.initialize(city_map)

    minimap.set_destination(destination)

    var instructions := Label.new()

    instructions.position = Vector2(24, 24)

    instructions.text = (
        "Demonstração do minimapa\n"
        + "WASD: movimentar\n"
        + "Q/E: girar\n"
        + "ESC: sair"
    )

    root.add_child(instructions)

    refresh_map()


func refresh_map() -> void:
    minimap.set_tracking(
        player_position,
        heading
    )

    var route := navigation.calculate_world_route(
        player_position,
        destination
    )

    minimap.set_route(route)

    minimap.set_distance(
        Vector2(
            player_position.x,
            player_position.z
        ).distance_to(
            Vector2(destination.x, destination.z)
        )
    )


func _process(delta: float) -> bool:
    if minimap == null:
        return false

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()
        return false

    var direction := Vector3.ZERO

    if Input.is_physical_key_pressed(KEY_W):
        direction.z -= 1

    if Input.is_physical_key_pressed(KEY_S):
        direction.z += 1

    if Input.is_physical_key_pressed(KEY_A):
        direction.x -= 1

    if Input.is_physical_key_pressed(KEY_D):
        direction.x += 1

    var changed := false

    if direction != Vector3.ZERO:
        player_position += (
            direction.normalized() * 15.0 * delta
        )

        changed = true

    if Input.is_physical_key_pressed(KEY_Q):
        heading -= delta * 2.0
        changed = true

    if Input.is_physical_key_pressed(KEY_E):
        heading += delta * 2.0
        changed = true

    if changed:
        refresh_map()

    return false
