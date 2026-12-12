extends RefCounted

const FRONT_POSITION := Vector3(-6.5, 0, 29.5)
const REAR_POSITION := Vector3(-6.5, 0, 42.5)

const CAR_MODEL := preload(
    "res://assets/models/vehicles/black_luxury_car/black-luxury-car.glb"
)

const PICKUP_MODEL := preload(
    "res://assets/models/vehicles/futuristic_electric_pickup/futuristic-electric-pickup.glb"
)

const PICKUP_SCALE := 2.8

const WIDTH := 9.226475
const FRONT_Z := -4.278743
const REAR_Z := 18.116944
const CAR_SCALE := 2.4

var root: Node3D


func generate(city: Node3D) -> void:
    root = Node3D.new()
    root.name = "CarDealership"
    city.add_child(root)
    root.position = FRONT_POSITION

    var wall := make_material(Color("#393b40"), 0.85)
    var floor_material := make_material(Color("#a5a5a1"), 0.55)
    var ceiling := make_material(Color("#d4d2cc"), 0.9)
    var frame := make_material(Color("#24272b"), 0.45)

    var depth := REAR_Z - FRONT_Z
    var center := (REAR_Z + FRONT_Z) * 0.5

    create_box(
        Vector3(0, 0.25, center),
        Vector3(WIDTH, 0.10, depth),
        floor_material, true
    )

    create_box(
        Vector3(0, 3.05, center),
        Vector3(WIDTH, 0.30, depth),
        ceiling, true
    )

    for side in [-1.0, 1.0]:
        create_box(
            Vector3(side * (WIDTH * 0.5 - 0.12), 1.6, center),
            Vector3(0.24, 2.7, depth),
            wall, true
        )

    create_box(
        Vector3(0, 1.6, REAR_Z - 0.12),
        Vector3(WIDTH, 2.7, 0.24),
        wall, true
    )

    create_storefront(frame)
    create_lighting()
    create_display_car()
    create_display_pickup()
    create_reception(frame)

    print("[Dealership] Showroom generated.")


func create_storefront(frame: StandardMaterial3D) -> void:
    var glass := StandardMaterial3D.new()
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.albedo_color = Color(0.76, 0.85, 0.90, 0.10)
    glass.roughness = 0.18
    glass.cull_mode = BaseMaterial3D.CULL_DISABLED
    glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var pane := MeshInstance3D.new()
    pane.name = "ShowroomGlass"

    var mesh := QuadMesh.new()
    mesh.size = Vector2(WIDTH - 0.48, 2.55)
    mesh.material = glass
    pane.mesh = mesh
    pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    root.add_child(pane)
    pane.position = Vector3(0, 1.575, FRONT_Z)
    pane.rotation.y = PI

    create_collision(
        Vector3(0, 1.575, FRONT_Z),
        Vector3(WIDTH, 2.55, 0.08)
    )

    for side in [-1.0, 1.0]:
        create_box(
            Vector3(side * (WIDTH * 0.5 - 0.12), 1.6, FRONT_Z),
            Vector3(0.24, 2.7, 0.24),
            frame, true
        )

    create_box(
        Vector3(0, 0.35, FRONT_Z),
        Vector3(WIDTH, 0.10, 0.16),
        frame
    )

    create_box(
        Vector3(0, 2.90, FRONT_Z),
        Vector3(WIDTH, 0.20, 0.24),
        frame
    )

    create_box(
        Vector3(0, 3.35, FRONT_Z - 0.12),
        Vector3(WIDTH, 0.48, 0.20),
        frame
    )

    var sign := Label3D.new()
    sign.text = "AUTOMÓVEIS"
    sign.font_size = 96
    sign.pixel_size = 0.004
    sign.modulate = Color("#f5eee1")
    sign.outline_size = 0
    sign.no_depth_test = false

    root.add_child(sign)
    sign.position = Vector3(0, 3.35, FRONT_Z - 0.23)
    sign.rotation.y = PI


func create_lighting() -> void:
    var warm := make_material(Color("#ffe1b8"), 0.6)
    warm.emission_enabled = true
    warm.emission = Color("#ffe1b8")
    warm.emission_energy_multiplier = 1.4

    var cool := make_material(Color("#c4dfff"), 0.6)
    cool.emission_enabled = true
    cool.emission = Color("#c4dfff")
    cool.emission_energy_multiplier = 1.2

    # Warm architectural ceiling strips.
    for x in [-3.5, 3.5]:
        create_box(
            Vector3(x, 2.86, 2.5),
            Vector3(0.10, 0.05, 10.0),
            warm
        )

    # Cool accent above the rear of the vehicle.
    create_box(
        Vector3(1.9, 2.86, 7.0),
        Vector3(3.2, 0.05, 0.12),
        cool
    )

    # Warm key light.
    create_spotlight(
        "WarmKeyLight",
        Vector3(-0.8, 2.75, 0.0),
        Vector3(1.9, 0.9, 3.2),
        Color("#ffd5a3"),
        2.4, 8.0, 42.0
    )

    # Cool rim light.
    create_spotlight(
        "CoolRimLight",
        Vector3(3.7, 2.75, 7.2),
        Vector3(1.9, 0.9, 4.8),
        Color("#b9d8ff"),
        1.8, 7.0, 38.0
    )

    # Soft neutral fill.
    create_spotlight(
        "NeutralFillLight",
        Vector3(3.6, 2.75, 1.0),
        Vector3(1.9, 0.8, 3.5),
        Color("#fff1df"),
        0.65, 7.0, 48.0
    )


    # Electric pickup accent lighting.
    create_box(
        Vector3(-1.9, 2.86, 4.6),
        Vector3(0.12, 0.05, 5.5),
        cool
    )

    create_spotlight(
        "PickupAccentLight",
        Vector3(-3.6, 2.75, 1.5),
        Vector3(-1.9, 1.0, 4.6),
        Color("#c2ddff"),
        2.2, 7.0, 42.0
    )


func create_spotlight(
    light_name: String,
    position_value: Vector3,
    target: Vector3,
    color: Color,
    energy: float,
    range_value: float,
    angle: float
) -> void:
    var light := SpotLight3D.new()
    light.name = light_name
    light.light_color = color
    light.light_energy = energy
    light.spot_range = range_value
    light.spot_angle = angle
    light.spot_attenuation = 1.5
    light.spot_angle_attenuation = 1.5
    light.shadow_enabled = false

    root.add_child(light)
    light.position = position_value
    light.look_at(root.to_global(target), Vector3.UP)


func create_display_car() -> void:
    var vehicle := Node3D.new()
    vehicle.name = "LuxuryCar01"
    root.add_child(vehicle)

    vehicle.position = Vector3(1.9, 0.30, 4.0)
    vehicle.rotation.y = PI

    var model := CAR_MODEL.instantiate() as Node3D
    model.scale = Vector3.ONE * CAR_SCALE
    model.position.y = 0.277329 * CAR_SCALE
    vehicle.add_child(model)

    create_collision(
        vehicle.position + Vector3(0, 0.664, 0),
        Vector3(0.792787, 0.553331, 1.904542) * CAR_SCALE
    )


func create_display_pickup() -> void:
    var vehicle := StaticBody3D.new()
    vehicle.name = "ElectricPickup01"

    root.add_child(vehicle)

    vehicle.position = Vector3(-1.9, 0.30, 4.6)
    vehicle.rotation.y = PI + deg_to_rad(12.0)

    var model := PICKUP_MODEL.instantiate() as Node3D
    model.scale = Vector3.ONE * PICKUP_SCALE
    model.position.y = 0.329642 * PICKUP_SCALE
    vehicle.add_child(model)

    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(
        0.800147,
        0.652402,
        1.895575
    ) * PICKUP_SCALE

    collider.shape = shape
    collider.position.y = shape.size.y * 0.5
    vehicle.add_child(collider)

    print("[Dealership] ElectricPickup01 displayed.")


func create_reception(material: StandardMaterial3D) -> void:
    create_box(
        Vector3(-2.5, 0.85, 10.0),
        Vector3(2.8, 1.1, 0.85),
        material, true
    )

    var top := make_material(Color("#c5c1b9"), 0.6)

    create_box(
        Vector3(-2.5, 1.43, 10.0),
        Vector3(2.95, 0.06, 0.95),
        top
    )


func make_material(color: Color, roughness: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    return material


func create_box(
    position_value: Vector3,
    size_value: Vector3,
    material: StandardMaterial3D,
    collision: bool = false
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = size_value
    mesh.material = material
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    root.add_child(visual)
    visual.position = position_value

    if collision:
        create_collision(position_value, size_value)


func create_collision(
    position_value: Vector3,
    size_value: Vector3
) -> void:
    var body := StaticBody3D.new()
    root.add_child(body)
    body.position = position_value

    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size_value
    collider.shape = shape

    body.add_child(collider)
