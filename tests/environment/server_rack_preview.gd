extends SceneTree

const ServerRack = preload(
    "res://scripts/environment/props/server_rack.gd"
)

var camera: Camera3D
var servers: Array[ServerRack] = []

var angle: float = 0.0
var distance: float = 4.5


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
        Color("#111923")
    )

    environment.environment.ambient_light_source = (
        Environment.AMBIENT_SOURCE_COLOR
    )

    environment.environment.ambient_light_color = (
        Color("#a9bed2")
    )

    environment.environment.ambient_light_energy = 0.5

    world.add_child(environment)

    var light := DirectionalLight3D.new()

    light.rotation_degrees = Vector3(-40, -25, 0)
    light.light_energy = 1.1
    light.shadow_enabled = false

    world.add_child(light)

    var floor_mesh := BoxMesh.new()

    floor_mesh.size = Vector3(6, 0.1, 5)

    var material := StandardMaterial3D.new()

    material.albedo_color = Color("#656e76")

    floor_mesh.material = material

    var floor_node := MeshInstance3D.new()

    floor_node.mesh = floor_mesh
    floor_node.position.y = -0.05

    world.add_child(floor_node)

    for index in range(3):
        var server := ServerRack.new()

        server.device_id = "server-%03d" % (index + 1)

        server.position.x = float(index - 1) * 1.1

        server.fault = index == 1
        server.powered = index != 2

        world.add_child(server)

        servers.append(server)

        var label := Label3D.new()

        label.position = Vector3(0, 2.35, 0)
        label.font_size = 32
        label.pixel_size = 0.003
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

        match index:
            0:
                label.text = "OPERACIONAL"
                label.modulate = Color("#71c9ae")

            1:
                label.text = "FALHA"
                label.modulate = Color("#ffb347")

            2:
                label.text = "DESLIGADO"
                label.modulate = Color("#94a3b8")

        server.add_child(label)

    camera = Camera3D.new()

    world.add_child(camera)

    camera.current = true

    update_camera()


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        1.65,
        -cos(angle) * distance
    )

    camera.look_at(Vector3(0, 1.1, 0))


func _process(delta: float) -> bool:
    if not is_instance_valid(camera):
        return false

    if Input.is_physical_key_pressed(KEY_Q):
        angle -= delta

    if Input.is_physical_key_pressed(KEY_E):
        angle += delta

    if Input.is_physical_key_pressed(KEY_W):
        distance = maxf(2.0, distance - delta * 2.0)

    if Input.is_physical_key_pressed(KEY_S):
        distance = minf(8.0, distance + delta * 2.0)

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false
