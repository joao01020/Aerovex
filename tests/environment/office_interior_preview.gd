extends SceneTree

const OfficeWorkstation = preload(
    "res://scripts/environment/props/office_workstation.gd"
)

const ServerRack = preload(
    "res://scripts/environment/props/server_rack.gd"
)

const WifiRouter = preload(
    "res://scripts/environment/props/wifi_router.gd"
)

const NetworkSwitch = preload(
    "res://scripts/environment/props/network_switch.gd"
)

const GlassPartition = preload(
    "res://scripts/environment/props/glass_partition.gd"
)

const ModularCeiling = preload(
    "res://scripts/environment/props/modular_ceiling.gd"
)

var ceiling: ModularCeiling

var world: Node3D
var camera: Camera3D

var angle: float = 0.0
var distance: float = 11.0
var camera_height: float = 6.0


func _initialize() -> void:
    call_deferred("create_preview")


func create_preview() -> void:
    world = Node3D.new()

    root.add_child(world)

    create_environment()
    create_room()
    create_workstations()
    create_server_room()
    create_partitions()
    create_ceiling()

    camera = Camera3D.new()

    world.add_child(camera)

    camera.current = true

    update_camera()


func create_environment() -> void:
    var environment := WorldEnvironment.new()

    environment.environment = Environment.new()

    environment.environment.background_mode = (
        Environment.BG_COLOR
    )

    environment.environment.background_color = (
        Color("#101820")
    )

    environment.environment.ambient_light_source = (
        Environment.AMBIENT_SOURCE_COLOR
    )

    environment.environment.ambient_light_color = (
        Color("#b8c9dc")
    )

    environment.environment.ambient_light_energy = 0.18

    world.add_child(environment)

    var light := DirectionalLight3D.new()

    light.rotation_degrees = Vector3(-65, -30, 0)
    light.light_energy = 0.25
    light.shadow_enabled = false

    world.add_child(light)



func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var mesh := BoxMesh.new()

    mesh.size = dimensions

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    mesh.material = material

    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.position = location

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    world.add_child(visual)


func create_room() -> void:
    box(
        Vector3(0, -0.08, 0),
        Vector3(12, 0.16, 10),
        Color("#777d82")
    )

    box(
        Vector3(0, 1.5, 4.9),
        Vector3(12, 3, 0.2),
        Color("#b0b4b8")
    )

    for x in [-5.9, 5.9]:
        box(
            Vector3(x, 1.5, 0),
            Vector3(0.2, 3, 10),
            Color("#a2a8ad")
        )

    # Floor tile joints.
    for index in range(-5, 6):
        box(
            Vector3(float(index), 0.002, 0),
            Vector3(0.012, 0.004, 10),
            Color("#656d73")
        )

    for index in range(-4, 5):
        box(
            Vector3(0, 0.003, float(index)),
            Vector3(12, 0.004, 0.012),
            Color("#656d73")
        )


func create_workstations() -> void:
    for index in range(4):
        var workstation := OfficeWorkstation.new()

        workstation.screen_mode = index

        workstation.position = Vector3(
            -4.0 + float(index % 2) * 3.0,
            0,
            -1.8 + float(index / 2) * 3.0
        )

        world.add_child(workstation)


func create_server_room() -> void:
    for index in range(3):
        var server := ServerRack.new()

        server.device_id = "office-server-%03d" % (
            index + 1
        )

        server.position = Vector3(
            2.4 + float(index) * 1.15,
            0,
            3.5
        )

        world.add_child(server)

    box(
        Vector3(3.6, 0.76, 0.6),
        Vector3(2.3, 0.08, 0.8),
        Color("#a18b70")
    )

    for x in [2.6, 4.6]:
        for z in [0.3, 0.9]:
            box(
                Vector3(x, 0.36, z),
                Vector3(0.06, 0.72, 0.06),
                Color("#50565d")
            )

    var router := WifiRouter.new()

    router.position = Vector3(3.0, 0.8, 0.6)

    world.add_child(router)

    var network_switch := NetworkSwitch.new()

    network_switch.position = Vector3(4.0, 0.8, 0.6)

    world.add_child(network_switch)


func create_partitions() -> void:
    var side_partition := GlassPartition.new()

    side_partition.width = 6.0
    side_partition.height = 3.0
    side_partition.panel_count = 5
    side_partition.has_door = true

    side_partition.position = Vector3(1.2, 0, 1.9)
    side_partition.rotation_degrees.y = 90

    world.add_child(side_partition)

    var front_partition := GlassPartition.new()

    front_partition.width = 4.7
    front_partition.height = 3.0
    front_partition.panel_count = 4
    front_partition.has_door = false

    front_partition.position = Vector3(3.55, 0, -1.1)

    world.add_child(front_partition)


func update_camera() -> void:
    camera.position = Vector3(
        sin(angle) * distance,
        camera_height,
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
        distance = maxf(3.0, distance - delta * 3.0)

    if Input.is_physical_key_pressed(KEY_S):
        distance = minf(18.0, distance + delta * 3.0)

    if Input.is_physical_key_pressed(KEY_R):
        camera_height = minf(
            12.0,
            camera_height + delta * 3.0
        )

    if Input.is_physical_key_pressed(KEY_F):
        camera_height = maxf(
            1.5,
            camera_height - delta * 3.0
        )

    if Input.is_physical_key_pressed(KEY_1):
        ceiling.set_power(true)

    if Input.is_physical_key_pressed(KEY_2):
        ceiling.set_power(false)

    if Input.is_physical_key_pressed(KEY_3):
        ceiling.restore_night_pattern()

    if Input.is_physical_key_pressed(KEY_4):
        ceiling.show()

    if Input.is_physical_key_pressed(KEY_5):
        ceiling.hide()

    if Input.is_physical_key_pressed(KEY_ESCAPE):
        quit()

    update_camera()

    return false


func create_ceiling() -> void:
    ceiling = ModularCeiling.new()

    ceiling.width = 12.0
    ceiling.depth = 10.0
    ceiling.position.y = 3.0

    ceiling.active_light_limit = 4

    world.add_child(ceiling)
