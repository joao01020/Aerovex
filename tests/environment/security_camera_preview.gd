extends SceneTree

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

var world: Node3D
var camera: Camera3D

var devices: Array[SecurityCamera] = []

var angle: float = 0.0
var distance: float = 3.2
var camera_height: float = 2.0


func _initialize() -> void:
    call_deferred("create_preview")


func create_preview() -> void:
    world = Node3D.new()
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

    light.rotation_degrees = Vector3(-40, -35, 0)
    light.light_energy = 1.3
    light.shadow_enabled = false

    world.add_child(light)

    create_box(
        Vector3(0, -0.05, 0),
        Vector3(5, 0.1, 4),
        Color("#777d82")
    )

    create_box(
        Vector3(0, 1.5, 0.6),
        Vector3(4, 3, 0.15),
        Color("#a2a8ad")
    )

    create_box(
        Vector3(0.8, 2.65, 0),
        Vector3(1.6, 0.1, 1.3),
        Color("#d1d5d7")
    )

    var bullet := SecurityCamera.new()

    bullet.camera_type = SecurityCamera.CameraType.BULLET
    bullet.device_id = "camera-bullet-001"

    bullet.position = Vector3(-0.8, 2.2, 0.50)

    world.add_child(bullet)
    devices.append(bullet)

    var dome := SecurityCamera.new()

    dome.camera_type = SecurityCamera.CameraType.DOME
    dome.device_id = "camera-dome-001"

    dome.position = Vector3(0.8, 2.60, 0)

    world.add_child(dome)
    devices.append(dome)

    camera = Camera3D.new()

    world.add_child(camera)
    camera.current = true

    update_camera()


func create_box(
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var material := StandardMaterial3D.new()
    material.albedo_color = color

    mesh.material = material

    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.position = location

    world.add_child(visual)


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        camera_height,
        -cos(angle) * distance
    )

    camera.look_at(Vector3(0, 2.2, 0))


func _process(delta: float) -> bool:
    if not is_instance_valid(camera):
        return false

    if Input.is_physical_key_pressed(KEY_Q):
        angle = maxf(-1.1, angle - delta)

    if Input.is_physical_key_pressed(KEY_E):
        angle = minf(1.1, angle + delta)

    if Input.is_physical_key_pressed(KEY_W):
        distance = maxf(0.8, distance - delta)

    if Input.is_physical_key_pressed(KEY_S):
        distance = minf(6.0, distance + delta)

    if Input.is_physical_key_pressed(KEY_R):
        camera_height = minf(
            3.0,
            camera_height + delta
        )

    if Input.is_physical_key_pressed(KEY_F):
        camera_height = maxf(
            0.8,
            camera_height - delta
        )

    if Input.is_physical_key_pressed(KEY_1):
        for device in devices:
            device.set_power(true)

    if Input.is_physical_key_pressed(KEY_2):
        for device in devices:
            device.set_power(false)

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false
