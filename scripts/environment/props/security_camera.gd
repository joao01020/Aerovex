extends Node3D

signal power_changed(value: bool)

enum CameraType {
    BULLET,
    DOME
}

@export var camera_type: CameraType = CameraType.BULLET
@export var device_id: String = "camera-001"

@export var powered: bool = true
@export var automatic_scan: bool = true

@export var scan_angle: float = 45.0
@export var scan_speed: float = 0.5
@export var detection_range: float = 18.0
@export var field_of_view: float = 75.0

const WHITE := Color("#d4d9dc")
const METAL := Color("#78838c")
const DARK := Color("#252d34")
const BLACK := Color("#10161c")
const LENS := Color("#294b60")
const RED := Color("#ef4444")

var materials: Dictionary = {}

var camera_head: Node3D
var optical_origin: Marker3D
var led_material: StandardMaterial3D

var elapsed: float = 0.0


func _ready() -> void:
    camera_head = Node3D.new()
    camera_head.name = "CameraHead"

    add_child(camera_head)

    match camera_type:
        CameraType.BULLET:
            create_bullet_camera()

        CameraType.DOME:
            create_dome_camera()

    update_power()

    if "--disable-static-mesh-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(self)
        removed += batcher.merge_children(camera_head)

        print("[SecurityCamera] Visuals removed: ", removed)


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.65

    if color.a < 1.0:
        material.transparency = (
            BaseMaterial3D.TRANSPARENCY_ALPHA
        )

    materials[color] = material

    return material


func create_visual(
    parent: Node3D,
    mesh: Mesh,
    location: Vector3,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.material_override = get_material(color)

    visual.position = location
    visual.rotation_degrees = rotation_value

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    return visual


func box(
    parent: Node3D,
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    return create_visual(
        parent,
        mesh,
        location,
        color
    )


func cylinder(
    parent: Node3D,
    location: Vector3,
    radius: float,
    length: float,
    color: Color,
    rotation_value: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var mesh := CylinderMesh.new()

    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = length

    mesh.radial_segments = 16
    mesh.rings = 1

    return create_visual(
        parent,
        mesh,
        location,
        color,
        rotation_value
    )


func sphere(
    parent: Node3D,
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    hemisphere: bool = false
) -> MeshInstance3D:
    var mesh := SphereMesh.new()

    mesh.radius = 0.5
    mesh.height = 1.0

    mesh.radial_segments = 16
    mesh.rings = 8
    mesh.is_hemisphere = hemisphere

    var visual := create_visual(
        parent,
        mesh,
        location,
        color
    )

    visual.scale = dimensions

    return visual


func create_bullet_camera() -> void:
    # Wall mounting plate.
    box(
        self,
        Vector3(0, 0, 0),
        Vector3(0.13, 0.18, 0.025),
        METAL
    )

    # Mounting screws.
    for x in [-0.045, 0.045]:
        for y in [-0.065, 0.065]:
            cylinder(
                self,
                Vector3(x, y, -0.017),
                0.008,
                0.008,
                DARK,
                Vector3(90, 0, 0)
            )

    # Support arm.
    box(
        self,
        Vector3(0, 0, -0.09),
        Vector3(0.045, 0.045, 0.17),
        WHITE
    )

    camera_head.position = Vector3(0, 0, -0.18)

    camera_head.rotation_degrees.x = -15.0

    cylinder(
        camera_head,
        Vector3(0, 0, -0.06),
        0.065,
        0.24,
        WHITE,
        Vector3(90, 0, 0)
    )

    # Protective upper cover.
    box(
        camera_head,
        Vector3(0, 0.067, -0.08),
        Vector3(0.15, 0.025, 0.28),
        WHITE
    )

    cylinder(
        camera_head,
        Vector3(0, 0, -0.184),
        0.058,
        0.018,
        DARK,
        Vector3(90, 0, 0)
    )

    create_lens(Vector3(0, 0, -0.20))

    # Infrared illuminator details.
    for index in range(8):
        var angle := float(index) * TAU / 8.0

        cylinder(
            camera_head,
            Vector3(
                sin(angle) * 0.043,
                cos(angle) * 0.043,
                -0.197
            ),
            0.006,
            0.005,
            Color("#713d3d"),
            Vector3(90, 0, 0)
        )

    create_indicator(
        camera_head,
        Vector3(0.045, -0.025, -0.199)
    )

    create_optical_origin(
        Vector3(0, 0, -0.225)
    )


func create_dome_camera() -> void:
    # Ceiling mounting base.
    cylinder(
        self,
        Vector3(0, -0.025, 0),
        0.115,
        0.05,
        WHITE
    )

    cylinder(
        self,
        Vector3(0, -0.055, 0),
        0.105,
        0.025,
        METAL
    )

    camera_head.position = Vector3(0, -0.075, 0)

    camera_head.rotation_degrees.x = -35.0

    sphere(
        camera_head,
        Vector3.ZERO,
        Vector3(0.14, 0.14, 0.14),
        DARK
    )

    create_lens(Vector3(0, 0, -0.068))

    create_optical_origin(
        Vector3(0, 0, -0.125)
    )

    # Transparent protective dome.
    var dome := sphere(
        self,
        Vector3(0, -0.065, 0),
        Vector3(0.205, 0.205, 0.205),
        Color(0.15, 0.22, 0.28, 0.30),
        true
    )

    dome.rotation_degrees.x = 180.0

    create_indicator(
        self,
        Vector3(0.075, -0.045, -0.075)
    )


func create_lens(location: Vector3) -> void:
    cylinder(
        camera_head,
        location,
        0.028,
        0.018,
        BLACK,
        Vector3(90, 0, 0)
    )

    cylinder(
        camera_head,
        location + Vector3(0, 0, -0.012),
        0.019,
        0.008,
        LENS,
        Vector3(90, 0, 0)
    )

    sphere(
        camera_head,
        location + Vector3(-0.005, 0.006, -0.018),
        Vector3(0.008, 0.008, 0.004),
        Color("#6b9db8")
    )


func create_indicator(
    parent: Node3D,
    location: Vector3
) -> void:
    var visual := sphere(
        parent,
        location,
        Vector3(0.012, 0.012, 0.012),
        RED
    )

    led_material = StandardMaterial3D.new()

    led_material.albedo_color = RED
    led_material.emission = RED
    led_material.emission_enabled = true
    led_material.emission_energy_multiplier = 1.8

    visual.material_override = led_material


func create_optical_origin(location: Vector3) -> void:
    optical_origin = Marker3D.new()

    optical_origin.name = "OpticalOrigin"
    optical_origin.position = location

    camera_head.add_child(optical_origin)


func _process(delta: float) -> void:
    if not powered:
        return

    elapsed += delta

    if automatic_scan:
        camera_head.rotation_degrees.y = (
            sin(elapsed * scan_speed) * scan_angle
        )

    if is_instance_valid(led_material):
        led_material.emission_enabled = (
            fmod(elapsed, 2.0) < 1.5
        )


func update_power() -> void:
    if is_instance_valid(led_material):
        led_material.albedo_color = (
            RED if powered else DARK
        )

        led_material.emission_enabled = powered

    set_process(powered)


func set_power(value: bool) -> void:
    if powered == value:
        return

    powered = value

    update_power()
    power_changed.emit(value)


func is_operational() -> bool:
    return powered


func get_view_direction() -> Vector3:
    if not is_instance_valid(optical_origin):
        return Vector3.FORWARD

    return (
        -optical_origin.global_transform.basis.z
    ).normalized()


func is_position_in_view(target: Vector3) -> bool:
    if not powered:
        return false

    if not is_instance_valid(optical_origin):
        return false

    if not target.is_finite():
        return false

    var offset := target - optical_origin.global_position
    var distance := offset.length()

    if distance <= 0.001:
        return false

    if distance > detection_range:
        return false

    var half_angle := deg_to_rad(
        clampf(field_of_view, 1.0, 179.0) / 2.0
    )

    return (
        get_view_direction().dot(offset.normalized())
        >= cos(half_angle)
    )


func get_device_information() -> Dictionary:
    return {
        "id": device_id,
        "type": "security_camera",
        "model": "bullet" if (
            camera_type == CameraType.BULLET
        ) else "dome",
        "powered": powered,
        "operational": is_operational(),
        "detection_range": detection_range,
        "field_of_view": field_of_view,
        "automatic_scan": automatic_scan
    }
