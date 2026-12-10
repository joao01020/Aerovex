extends Node3D

signal power_changed(value: bool)

@export var powered: bool = true
@export var emit_light: bool = true
@export var light_energy: float = 1.5
@export var light_range: float = 4.5
@export var light_color: Color = Color("#fff1dc")

const FRAME := Color("#92999e")
const DIFFUSER := Color("#e6e9eb")
const OFF_COLOR := Color("#9da5ab")

var diffuser_material: StandardMaterial3D
var light_source: SpotLight3D


func _ready() -> void:
    create_fixture()
    create_light_source()
    update_power()


func create_box(
    location: Vector3,
    dimensions: Vector3,
    material: StandardMaterial3D
) -> MeshInstance3D:
    var mesh := BoxMesh.new()

    mesh.size = dimensions
    mesh.material = material

    var visual := MeshInstance3D.new()

    visual.mesh = mesh
    visual.position = location

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    return visual


func create_fixture() -> void:
    var frame_material := StandardMaterial3D.new()

    frame_material.albedo_color = FRAME
    frame_material.roughness = 0.8

    create_box(
        Vector3(0, -0.025, 0),
        Vector3(1.18, 0.05, 0.58),
        frame_material
    )

    diffuser_material = StandardMaterial3D.new()
    diffuser_material.roughness = 0.65

    create_box(
        Vector3(0, -0.055, 0),
        Vector3(1.10, 0.012, 0.50),
        diffuser_material
    )

    for x in [-0.36, 0.0, 0.36]:
        create_box(
            Vector3(x, -0.063, 0),
            Vector3(0.012, 0.004, 0.50),
            frame_material
        )


func create_light_source() -> void:
    if not emit_light:
        return

    light_source = SpotLight3D.new()

    light_source.position.y = -0.08
    light_source.rotation_degrees.x = -90.0

    light_source.light_color = light_color
    light_source.light_energy = light_energy
    light_source.spot_range = light_range
    light_source.spot_angle = 65.0
    light_source.spot_attenuation = 1.0
    light_source.shadow_enabled = false

    add_child(light_source)


func update_power() -> void:
    if is_instance_valid(diffuser_material):
        diffuser_material.albedo_color = (
            DIFFUSER if powered else OFF_COLOR
        )

        diffuser_material.emission_enabled = powered
        diffuser_material.emission = light_color
        diffuser_material.emission_energy_multiplier = 2.0

    if is_instance_valid(light_source):
        light_source.visible = powered


func set_power(value: bool) -> void:
    if powered == value:
        return

    powered = value

    update_power()
    power_changed.emit(value)


func is_operational() -> bool:
    return powered
