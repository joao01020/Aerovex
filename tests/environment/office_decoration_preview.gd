extends SceneTree

const OfficeDecoration = preload(
    "res://scripts/environment/props/office_decoration.gd"
)

var world: Node3D
var camera: Camera3D
var clock: OfficeDecoration

var angle: float = 0.0
var distance: float = 7.0
var camera_height: float = 2.5

var elapsed: float = 0.0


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

    light.rotation_degrees = Vector3(-55, -35, 0)
    light.light_energy = 1.3
    light.shadow_enabled = false

    world.add_child(light)

    create_box(
        Vector3(0, -0.05, 0),
        Vector3(8, 0.10, 5),
        Color("#777d82")
    )

    create_box(
        Vector3(0, 1.5, 1.0),
        Vector3(7, 3, 0.15),
        Color("#a2a8ad")
    )

    create_decoration(
        OfficeDecoration.DecorationType.PLANT,
        Vector3(-2.7, 0, 0)
    )

    create_decoration(
        OfficeDecoration.DecorationType.WASTE_BIN,
        Vector3(-1.5, 0, 0)
    )

    clock = create_decoration(
        OfficeDecoration.DecorationType.WALL_CLOCK,
        Vector3(-1.5, 2.25, 0.90)
    )

    create_decoration(
        OfficeDecoration.DecorationType.WALL_ART,
        Vector3(0, 1.8, 0.90)
    )

    create_decoration(
        OfficeDecoration.DecorationType.FIRE_EXTINGUISHER,
        Vector3(1.2, 0.25, 0.75)
    )

    create_decoration(
        OfficeDecoration.DecorationType.WATER_DISPENSER,
        Vector3(2.5, 0, 0)
    )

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


func create_decoration(
    type: OfficeDecoration.DecorationType,
    location: Vector3
) -> OfficeDecoration:
    var decoration := OfficeDecoration.new()

    decoration.decoration_type = type
    decoration.position = location

    world.add_child(decoration)

    return decoration


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        camera_height,
        -cos(angle) * distance
    )

    camera.look_at(Vector3(0, 1.25, 0))


func _process(delta: float) -> bool:
    if not is_instance_valid(camera):
        return false

    elapsed += delta

    if is_instance_valid(clock):
        var seconds := floori(elapsed)

        clock.set_clock_time(
            23,
            floori(float(seconds) / 60.0) % 60,
            seconds % 60
        )

    if Input.is_physical_key_pressed(KEY_Q):
        angle = maxf(-1.2, angle - delta)

    if Input.is_physical_key_pressed(KEY_E):
        angle = minf(1.2, angle + delta)

    if Input.is_physical_key_pressed(KEY_W):
        distance = maxf(2.0, distance - delta * 2.0)

    if Input.is_physical_key_pressed(KEY_S):
        distance = minf(12.0, distance + delta * 2.0)

    if Input.is_physical_key_pressed(KEY_R):
        camera_height = minf(
            5.0,
            camera_height + delta * 2.0
        )

    if Input.is_physical_key_pressed(KEY_F):
        camera_height = maxf(
            0.5,
            camera_height - delta * 2.0
        )

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false
