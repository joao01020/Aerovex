extends SceneTree

const OfficeStorage = preload(
    "res://scripts/environment/props/office_storage.gd"
)

var camera: Camera3D
var angle: float = 0.0
var distance: float = 5.5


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

    mesh.size = Vector3(7, 0.1, 5)

    var material := StandardMaterial3D.new()

    material.albedo_color = Color("#777d82")

    mesh.material = material

    var floor_node := MeshInstance3D.new()

    floor_node.mesh = mesh
    floor_node.position.y = -0.05

    world.add_child(floor_node)

    for index in range(3):
        var storage := OfficeStorage.new()

        storage.storage_type = index
        storage.storage_seed = 2026 + index

        storage.position.x = float(index - 1) * 1.65

        world.add_child(storage)

    camera = Camera3D.new()

    world.add_child(camera)

    camera.current = true

    update_camera()


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        2.5,
        -cos(angle) * distance
    )

    camera.look_at(Vector3(0, 1.0, 0))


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
        distance = minf(10.0, distance + delta * 2.0)

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false
