extends Node3D

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

const SurveillanceService = preload(
    "res://scripts/surveillance/surveillance_service.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

const SecurityIncident = preload(
    "res://scripts/surveillance/security_incident.gd"
)

const CAMERA_RANGE := 18.0
const CAMERA_FOV := 70.0
const SCAN_SPEED := 0.25

@onready var drone = $"../Drone"
@onready var player: Node3D = $"../Player"
@onready var tutorial = $"../TutorialService"
@onready var mission_service = $"../MissionService"

var surveillance: SurveillanceService
var cameras: Array[SecurityCamera] = []

var pole_material: StandardMaterial3D
var operation_started: bool = false


func _ready() -> void:
    surveillance = SurveillanceService.new()
    surveillance.name = "SurveillanceService"
    add_child(surveillance)

    pole_material = StandardMaterial3D.new()
    pole_material.albedo_color = Color("#59636d")
    pole_material.metallic = 0.3
    pole_material.roughness = 0.8

    generate_cameras()
    var startup_city := get_node_or_null("../City")
    if startup_city != null and startup_city.has_method("wait_for_startup_generation"):
        await startup_city.call("wait_for_startup_generation")
    create_atm_camera()

    if (
        "--disable-surveillance-region-batching" not in OS.get_cmdline_user_args()
        and "--disable-static-mesh-batching" not in OS.get_cmdline_user_args()
    ):
        batch_static_camera_mounts()

    surveillance.drone_detected.connect(
        on_drone_detected
    )

    surveillance.player_detected.connect(
        on_player_detected
    )

    mission_service.security_incident_resolved.connect(
        on_security_incident_resolved
    )

    print(
        "[Surveillance] Registered cameras: ",
        surveillance.get_camera_count()
    )


func generate_cameras() -> void:
    create_camera(
        "camera-001",
        Vector3(-13.5, 0.2, -24),
        3.0, 90.0, 5.0,
        SecurityCamera.CameraType.BULLET
    )

    create_camera(
        "camera-002",
        Vector3(13.559, 0.200, -24.082),
        3.0, 90.0, 5.0,
        SecurityCamera.CameraType.BULLET
    )

    create_camera(
        "camera-003",
        Vector3(-22.5, 0.2, -42),
        4.0, 180.0, 8.0,
        SecurityCamera.CameraType.DOME
    )

    create_camera(
        "camera-004",
        Vector3(12.725, 0.200, 48.767),
        4.0, 0.0, 8.0,
        SecurityCamera.CameraType.BULLET
    )

    create_camera(
        "camera-005",
        Vector3(-13.324, 0.200, 43.156),
        4.0, 180.0, 8.0,
        SecurityCamera.CameraType.BULLET
    )

    create_camera(
        "camera-006",
        Vector3(-30, 0.2, -13.5),
        6.0, 0.0, 15.0,
        SecurityCamera.CameraType.DOME
    )


    create_camera(
        "camera-007",
        Vector3(-5.297, 0.200, 7.244),
        3.0, 90.0, 5.0,
        SecurityCamera.CameraType.BULLET
    )

    create_camera(
        "camera-008",
        Vector3(-6.037, 0.200, 8.889),
        3.0, -90.0, 5.0,
        SecurityCamera.CameraType.BULLET
    )


func create_camera(
    camera_id: String,
    base: Vector3,
    height: float,
    heading: float,
    max_altitude: float,
    model: SecurityCamera.CameraType
) -> void:
    var mount := Node3D.new()
    mount.name = camera_id.replace("-", "_")
    mount.position = base
    mount.rotation_degrees.y = heading

    add_child(mount)

    var pole := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = Vector3(0.16, height, 0.16)

    pole.mesh = mesh
    pole.position.y = height / 2.0
    pole.material_override = pole_material

    pole.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    mount.add_child(pole)

    var camera := SecurityCamera.new()

    camera.device_id = camera_id
    camera.camera_type = model
    camera.position = Vector3(0, height, -0.12)

    camera.automatic_scan = true
    camera.scan_angle = 45.0
    camera.scan_speed = SCAN_SPEED
    camera.detection_range = CAMERA_RANGE
    camera.field_of_view = CAMERA_FOV

    mount.add_child(camera)

    if surveillance.register_camera(
        camera, max_altitude
    ):
        cameras.append(camera)
    else:
        push_error(
            "Camera registration failed: " + camera_id
        )


func should_enable_surveillance() -> bool:
    return true


func _physics_process(delta: float) -> void:
    if not is_instance_valid(surveillance):
        return

    surveillance.set_enabled(
        should_enable_surveillance()
    )

    var operation_active: bool = (
        not tutorial.is_preparing_operation()
    )

    if operation_active and not operation_started:
        surveillance.reset_exposure()

    operation_started = operation_active

    surveillance.update_targets(
        drone.global_position,
        not drone.is_stored()
        and not drone.reset_requested
        and drone.get_aircraft_status() != "DESTROYED",
        player.global_position + Vector3(0, 1.0, 0),
        true,
        delta
    )


func get_surveillance() -> SurveillanceService:
    return surveillance


func on_drone_detected(camera_id: String) -> void:
    print("[Surveillance] Drone detected by ", camera_id)

    print("[Incident Debug] Tutorial step: ", tutorial.get_current_step())
    print("[Incident Debug] Preparing: ", tutorial.is_preparing_operation())
    print("[Incident Debug] Launch registered: ", drone.has_launch_position)
    print("[Incident Debug] Launch position: ", drone.get_launch_position())
    print("[Incident Debug] Active incident: ", mission_service.has_security_incident())

    if not drone.has_launch_position:
        print("[Incident Debug] Blocked: missing launch position")
        return

    if mission_service.has_security_incident():
        print("[Incident Debug] Blocked: incident already active")
        return

    var started: bool = mission_service.begin_security_incident(
        camera_id,
        drone.get_launch_position()
    )

    print("[Incident Debug] Incident started: ", started)


func on_security_incident_resolved() -> void:
    surveillance.reset_exposure()

    print("[Surveillance] Detection state reset.")


func on_player_detected(camera_id: String) -> void:
    print("[Surveillance] Player detected by ", camera_id)

    if mission_service.has_security_incident():
        return

    var started: bool = mission_service.begin_security_incident(
        camera_id,
        player.global_position,
        SecurityIncident.TargetType.PLAYER
    )

    if not started:
        surveillance.reset_exposure()

    print("[Incident] Player incident started: ", started)


func create_atm_camera() -> void:
    var atm := get_parent().find_child(
        "CommercialATM", true, false
    ) as Node3D

    if not is_instance_valid(atm):
        push_warning("[Surveillance] ATM not found")
        return

    var camera := SecurityCamera.new()

    camera.name = "ATMSecurityCamera"
    camera.device_id = "atm-camera-001"
    camera.camera_type = SecurityCamera.CameraType.BULLET
    camera.automatic_scan = false
    camera.detection_range = 8.0
    camera.field_of_view = 75.0

    add_child(camera)

    camera.global_position = atm.to_global(
        Vector3(-1.5, 3.0, -0.27)
    )

    var target := atm.to_global(
        Vector3(0, 1.15, 1.1)
    )

    var outward := atm.global_transform.basis.z.normalized()

    camera.look_at(
        camera.global_position + outward,
        Vector3.UP
    )

    camera.camera_head.look_at(target, Vector3.UP)

    if surveillance.register_camera(camera, 5.0):
        cameras.append(camera)

        print(
            "[Surveillance] ATM camera registered at: ",
            camera.global_position
        )
    else:
        camera.queue_free()
        push_error("[Surveillance] ATM camera registration failed")


func batch_static_camera_mounts() -> void:
    var entries: Array[Dictionary] = []

    for camera in cameras:
        if not is_instance_valid(camera):
            continue

        # Only fixed camera parts.
        # CameraHead and OpticalOrigin remain independent.
        for child in camera.get_children():
            var visual := child as MeshInstance3D

            if visual == null or visual.get_child_count() != 0:
                continue

            var material := visual.get_active_material(0)

            if material == null:
                continue

            if not camera.materials.values().has(material):
                continue

            entries.append({
                "visual": visual,
                "material_key": (
                    "CameraPalette_" + str(material.albedo_color)
                )
            })

        var mount := camera.get_parent()

        if mount == self:
            continue

        for child in mount.get_children():
            var pole := child as MeshInstance3D

            if pole == null or pole.get_child_count() != 0:
                continue

            if pole.get_active_material(0) != pole_material:
                continue

            entries.append({
                "visual": pole
            })

    var batcher = preload(
        "res://scripts/environment/optimization/regional_static_batcher.gd"
    )

    batcher.merge_regions(
        self,
        entries,
        36.0,
        "SurveillanceRegionBatch"
    )
