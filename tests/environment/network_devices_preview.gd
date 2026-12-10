extends SceneTree

const WifiRouter = preload(
    "res://scripts/environment/props/wifi_router.gd"
)

const NetworkSwitch = preload(
    "res://scripts/environment/props/network_switch.gd"
)

var camera: Camera3D
var router: WifiRouter
var network_switch: NetworkSwitch

var angle: float = 0.0
var distance: float = 1.4


func _initialize() -> void:
    call_deferred("create_preview")


func create_preview() -> void:
    var world := Node3D.new()
    root.add_child(world)

    var environment := WorldEnvironment.new()
    environment.environment = Environment.new()

    environment.environment.background_mode = (
        Environment.BG_COLOR
    )

    environment.environment.background_color = (
        Color("#17212b")
    )

    environment.environment.ambient_light_source = (
        Environment.AMBIENT_SOURCE_COLOR
    )

    environment.environment.ambient_light_color = (
        Color("#b8c9dc")
    )

    environment.environment.ambient_light_energy = 0.65

    world.add_child(environment)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-55, -35, 0)
    light.light_energy = 1.3
    light.shadow_enabled = false

    world.add_child(light)

    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.6, 0.06, 0.9)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#a18b70")
    mesh.material = material

    var table := MeshInstance3D.new()
    table.mesh = mesh
    table.position.y = -0.03

    world.add_child(table)

    router = WifiRouter.new()
    router.position.x = -0.32

    world.add_child(router)

    network_switch = NetworkSwitch.new()
    network_switch.position.x = 0.30

    world.add_child(network_switch)

    camera = Camera3D.new()
    world.add_child(camera)
    camera.current = true

    update_camera()


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        distance * 0.48,
        -cos(angle) * distance
    )

    camera.look_at(Vector3(0, 0.08, 0))


func _process(delta: float) -> bool:
    if not is_instance_valid(camera):
        return false

    if Input.is_physical_key_pressed(KEY_Q):
        angle -= delta

    if Input.is_physical_key_pressed(KEY_E):
        angle += delta

    if Input.is_physical_key_pressed(KEY_W):
        distance = maxf(0.5, distance - delta)

    if Input.is_physical_key_pressed(KEY_S):
        distance = minf(3.0, distance + delta)

    if Input.is_physical_key_pressed(KEY_1):
        router.set_power(true)
        network_switch.set_power(true)

    if Input.is_physical_key_pressed(KEY_2):
        router.set_power(false)
        network_switch.set_power(false)

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false
