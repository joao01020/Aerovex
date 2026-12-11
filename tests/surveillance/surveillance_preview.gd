extends SceneTree

const DroneScene = preload(
    "res://scenes/aircraft/drone.tscn"
)

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

const SurveillanceService = preload(
    "res://scripts/surveillance/surveillance_service.gd"
)

const FollowCamera = preload(
    "res://scripts/controllers/follow_camera.gd"
)

const CameraManager = preload(
    "res://scripts/controllers/camera_manager.gd"
)

const CAMERA_ID := "camera-001"
const MAX_ALTITUDE := 8.0

var world: Node3D
var drone: RigidBody3D
var security_camera: SecurityCamera
var surveillance: SurveillanceService

var overview_camera: Camera3D
var follow_camera: Camera3D
var camera_manager: Node

var cone: MeshInstance3D
var cone_material: StandardMaterial3D

var status_label: Label
var altitude_label: Label
var camera_label: Label
var exposure_bar: ProgressBar

var previous_keys: Dictionary = {}


func _initialize() -> void:
    call_deferred("setup")


func setup() -> void:
    world = Node3D.new()
    world.name = "SurveillancePreview"
    root.add_child(world)

    create_environment()
    create_ground()
    create_drone()
    create_security_camera()
    create_surveillance()
    create_view_cameras()
    create_detection_cone()
    create_interface()


func create_environment() -> void:
    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()

    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#18212b")

    environment.ambient_light_source = (
        Environment.AMBIENT_SOURCE_COLOR
    )

    environment.ambient_light_color = Color("#cbd5e1")
    environment.ambient_light_energy = 0.8

    environment_node.environment = environment
    world.add_child(environment_node)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-55, -30, 0)
    light.light_energy = 1.2
    light.shadow_enabled = false

    world.add_child(light)


func create_ground() -> void:
    var ground := StaticBody3D.new()
    ground.position.y = -0.25

    var mesh := BoxMesh.new()
    mesh.size = Vector3(100, 0.5, 100)

    var visual := MeshInstance3D.new()
    visual.mesh = mesh

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#303c46")
    visual.material_override = material

    ground.add_child(visual)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = mesh.size
    collision.shape = shape

    ground.add_child(collision)
    world.add_child(ground)

    var grid := ImmediateMesh.new()

    var grid_material := StandardMaterial3D.new()
    grid_material.shading_mode = (
        BaseMaterial3D.SHADING_MODE_UNSHADED
    )
    grid_material.albedo_color = Color("#455563")

    grid.surface_begin(
        Mesh.PRIMITIVE_LINES,
        grid_material
    )

    for index in range(-25, 26):
        var coordinate := float(index) * 2.0

        grid.surface_add_vertex(
            Vector3(coordinate, 0.01, -50)
        )
        grid.surface_add_vertex(
            Vector3(coordinate, 0.01, 50)
        )
        grid.surface_add_vertex(
            Vector3(-50, 0.01, coordinate)
        )
        grid.surface_add_vertex(
            Vector3(50, 0.01, coordinate)
        )

    grid.surface_end()

    var grid_visual := MeshInstance3D.new()
    grid_visual.mesh = grid
    world.add_child(grid_visual)


func create_drone() -> void:
    drone = DroneScene.instantiate() as RigidBody3D
    drone.position = Vector3(0, 0.4, 6)

    world.add_child(drone)


func create_security_camera() -> void:
    var pole := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = Vector3(0.18, 3.0, 0.18)
    pole.mesh = mesh
    pole.position = Vector3(0, 1.5, 0.2)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#64748b")

    pole.material_override = material
    world.add_child(pole)

    security_camera = SecurityCamera.new()

    security_camera.device_id = CAMERA_ID
    security_camera.position = Vector3(0, 3, 0)
    security_camera.automatic_scan = true
    security_camera.scan_angle = 45.0
    security_camera.scan_speed = 0.5
    security_camera.detection_range = 18.0
    security_camera.field_of_view = 70.0

    world.add_child(security_camera)


func create_surveillance() -> void:
    surveillance = SurveillanceService.new()
    world.add_child(surveillance)

    if not surveillance.register_camera(
        security_camera,
        MAX_ALTITUDE
    ):
        push_error("Camera registration failed")
        quit(1)
        return

    surveillance.set_enabled(true)

    surveillance.drone_detected.connect(
        on_drone_detected
    )


func create_view_cameras() -> void:
    follow_camera = FollowCamera.new()
    follow_camera.target = drone
    follow_camera.position = Vector3(0, 4, 11)

    world.add_child(follow_camera)

    camera_manager = CameraManager.new()
    camera_manager.third_person_camera = follow_camera
    camera_manager.fpv_camera = drone.get_node("FPVCamera")

    world.add_child(camera_manager)

    overview_camera = Camera3D.new()

    overview_camera.projection = (
        Camera3D.PROJECTION_ORTHOGONAL
    )

    overview_camera.size = 42.0
    overview_camera.position = Vector3(0, 40, -5)
    overview_camera.rotation_degrees.x = -90.0

    world.add_child(overview_camera)

    overview_camera.make_current()


func create_detection_cone() -> void:
    cone = MeshInstance3D.new()

    cone_material = StandardMaterial3D.new()

    cone_material.shading_mode = (
        BaseMaterial3D.SHADING_MODE_UNSHADED
    )

    cone_material.transparency = (
        BaseMaterial3D.TRANSPARENCY_ALPHA
    )

    cone_material.cull_mode = (
        BaseMaterial3D.CULL_DISABLED
    )

    cone_material.albedo_color = Color(
        1.0, 0.15, 0.15, 0.28
    )

    var mesh := ImmediateMesh.new()

    mesh.surface_begin(
        Mesh.PRIMITIVE_TRIANGLES,
        cone_material
    )

    var segments := 32

    for index in range(segments):
        var first_angle := deg_to_rad(
            lerpf(
                -35.0,
                35.0,
                float(index) / segments
            )
        )

        var second_angle := deg_to_rad(
            lerpf(
                -35.0,
                35.0,
                float(index + 1) / segments
            )
        )

        mesh.surface_add_vertex(Vector3.ZERO)

        mesh.surface_add_vertex(
            Vector3(
                sin(first_angle) * 18.0,
                0,
                -cos(first_angle) * 18.0
            )
        )

        mesh.surface_add_vertex(
            Vector3(
                sin(second_angle) * 18.0,
                0,
                -cos(second_angle) * 18.0
            )
        )

    mesh.surface_end()

    cone.mesh = mesh
    cone.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    world.add_child(cone)


func update_detection_cone() -> void:
    var origin := security_camera.optical_origin.global_position
    var direction := security_camera.get_view_direction()

    cone.global_position = Vector3(
        origin.x, 0.025, origin.z
    )

    cone.rotation.y = atan2(
        -direction.x,
        -direction.z
    )

    var safe := drone.global_position.y > MAX_ALTITUDE

    if safe or not security_camera.is_operational():
        cone_material.albedo_color = Color(
            0.5, 0.55, 0.6, 0.18
        )
    else:
        cone_material.albedo_color = Color(
            1.0, 0.15, 0.15, 0.28
        )


func create_interface() -> void:
    var layer := CanvasLayer.new()
    world.add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(20, 20)
    panel.custom_minimum_size = Vector2(320, 0)

    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.06, 0.09, 0.94)
    style.set_corner_radius_all(8)
    style.set_content_margin_all(16)

    panel.add_theme_stylebox_override("panel", style)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    layer.add_child(panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)
    panel.add_child(layout)

    create_label(layout, "TESTE DE VIGILÂNCIA", 19)

    status_label = create_label(
        layout, "SEGURO", 22
    )

    altitude_label = create_label(
        layout, "Altitude: 0,0 m", 15
    )

    camera_label = create_label(
        layout, "Câmera: ativa", 15
    )

    create_label(
        layout, "Limite de detecção: 8 m", 14
    )

    exposure_bar = ProgressBar.new()
    exposure_bar.max_value = 100.0
    exposure_bar.custom_minimum_size.y = 22

    layout.add_child(exposure_bar)

    create_label(
        layout,
        "F: Armar motores\n"
        + "WASD: Movimentação\n"
        + "Espaço / Shift: Subir / Descer\n"
        + "Q / E: Rotação\n"
        + "C: Alternar câmera de voo\n"
        + "O: Visão superior\n"
        + "P: Energia da câmera\n"
        + "L: Alternar rotação automática\n"
        + "K: Reiniciar detecção\n"
        + "T: Reiniciar drone\n"
        + "ESC: Sair",
        14
    )


func create_label(
    parent: Control,
    content: String,
    font_size: int
) -> Label:
    var label := Label.new()

    label.text = content
    label.add_theme_font_size_override(
        "font_size", font_size
    )

    parent.add_child(label)

    return label


func update_interface() -> void:
    var ratio := surveillance.get_max_exposure_ratio()

    exposure_bar.value = ratio * 100.0

    altitude_label.text = (
        "Altitude: %.2f m" % drone.global_position.y
    )

    camera_label.text = (
        "Câmera: ativa"
        if security_camera.is_operational()
        else "Câmera: desligada"
    )

    if surveillance.is_drone_detected():
        status_label.text = "DETECTADO"
        status_label.modulate = Color("#ef4444")

    elif ratio > 0.0:
        status_label.text = "EXPOSIÇÃO"
        status_label.modulate = Color("#ffb347")

    else:
        status_label.text = "SEGURO"
        status_label.modulate = Color("#7fffd0")


func key_pressed_once(key: int) -> bool:
    var pressed := Input.is_physical_key_pressed(key)
    var previous: bool = previous_keys.get(key, false)

    previous_keys[key] = pressed

    return pressed and not previous


func _physics_process(delta: float) -> bool:
    if not is_instance_valid(surveillance):
        return false

    surveillance.update_surveillance(
        drone.global_position,
        delta,
        not drone.is_stored()
        and not drone.reset_requested
        and drone.get_aircraft_status() != "DESTROYED"
    )

    return false


func _process(_delta: float) -> bool:
    if not is_instance_valid(cone):
        return false

    if key_pressed_once(KEY_ESCAPE):
        return true

    if key_pressed_once(KEY_P):
        security_camera.set_power(
            not security_camera.is_operational()
        )

    if key_pressed_once(KEY_K):
        surveillance.reset_exposure()

    if key_pressed_once(KEY_L):
        security_camera.automatic_scan = (
            not security_camera.automatic_scan
        )

    if key_pressed_once(KEY_O):
        if overview_camera.current:
            follow_camera.make_current()
            camera_manager.fpv_enabled = false
        else:
            overview_camera.make_current()

    update_detection_cone()
    update_interface()

    return false


func on_drone_detected(camera_id: String) -> void:
    print("[Surveillance] Drone detected by ", camera_id)
