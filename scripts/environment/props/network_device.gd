extends Node3D

signal power_changed(value: bool)

@export var device_id: String = "network-001"
@export var powered: bool = true

const DARK := Color("#171e25")
const METAL := Color("#444e57")
const SILVER := Color("#929ca4")
const GREEN := Color("#55e6a5")
const BLUE := Color("#4e9fff")

var batches: Dictionary = {}
var led_materials: Array[StandardMaterial3D] = []
var led_colors: Array[Color] = []

var elapsed: float = 0.0
var animation_step: int = 0


func _ready() -> void:
    build_device()
    flush_batches()
    update_leds()


func build_device() -> void:
    pass


func get_device_type() -> String:
    return "network_device"


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    if not batches.has(color):
        batches[color] = []

    batches[color].append(
        Transform3D(
            Basis.IDENTITY.scaled(dimensions),
            location
        )
    )


func flush_batches() -> void:
    for color in batches:
        var material := StandardMaterial3D.new()
        material.albedo_color = color
        material.roughness = 0.8

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = material

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh

        var transforms: Array = batches[color]

        multimesh.instance_count = transforms.size()

        for index in range(transforms.size()):
            multimesh.set_instance_transform(
                index,
                transforms[index]
            )

        var visual := MultiMeshInstance3D.new()
        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

    batches.clear()


func create_led(
    location: Vector3,
    color: Color
) -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color

    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.009, 0.006, 0.004)
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = location

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    led_materials.append(material)
    led_colors.append(color)


func create_collision(
    location: Vector3,
    dimensions: Vector3
) -> void:
    var body := StaticBody3D.new()
    body.name = "DeviceCollision"

    add_child(body)
    body.position = location

    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)


func _process(delta: float) -> void:
    elapsed += delta

    if elapsed < 0.25:
        return

    elapsed = fmod(elapsed, 0.25)
    animation_step = (animation_step + 1) % 60

    update_leds()


func update_leds() -> void:
    for index in range(led_materials.size()):
        var material := led_materials[index]

        var active := powered and (
            index == 0
            or (animation_step + index * 3) % 5 != 0
        )

        material.albedo_color = (
            led_colors[index] if active else DARK
        )

        material.emission_enabled = active
        material.emission = led_colors[index]
        material.emission_energy_multiplier = 1.5


func set_power(value: bool) -> void:
    if powered == value:
        return

    powered = value
    update_leds()
    power_changed.emit(value)


func is_operational() -> bool:
    return powered


func get_device_information() -> Dictionary:
    return {
        "id": device_id,
        "type": get_device_type(),
        "powered": powered,
        "operational": is_operational()
    }
