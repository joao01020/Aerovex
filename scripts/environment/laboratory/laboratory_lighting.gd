extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

var lights: Array[OmniLight3D] = []

var powered := true
var rendering_enabled := true

var fixture_material: StandardMaterial3D


func _ready() -> void:
    fixture_material = StandardMaterial3D.new()
    fixture_material.albedo_color = Color("#dce5eb")
    fixture_material.emission_enabled = true
    fixture_material.emission = Color("#dce5eb")
    fixture_material.emission_energy_multiplier = 0.8

    var positions: Array[Vector3] = [
        Vector3(-9.0, -0.8, -6.0),
        Vector3(7.5, -0.8, -6.0),
        Vector3(-7.0, -0.8, 3.5),
        Vector3(6.0, -0.8, 3.5),
        Vector3(0.0, -0.8, 9.5),
        Vector3(1.5, -0.8, -9.0)
    ]

    create_fixtures(positions)

    for position in positions:
        create_light(position)

    update_lighting()

    print("[LaboratoryLighting] Lights: ", lights.size())


func create_fixtures(
    positions: Array[Vector3]
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.5, 0.10, 0.22)
    mesh.material = fixture_material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = positions.size()

    for i in range(positions.size()):
        multimesh.set_instance_transform(
            i,
            Transform3D(Basis.IDENTITY, positions[i])
        )

    var batch := MultiMeshInstance3D.new()
    batch.name = "CeilingFixturesBatch"
    batch.multimesh = multimesh

    batch.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(batch)


func create_light(position: Vector3) -> void:
    var light := OmniLight3D.new()

    light.light_color = Color("#dce5eb")
    light.light_energy = 1.1
    light.omni_range = 6.0
    light.omni_attenuation = 1.5
    light.shadow_enabled = false

    add_child(light)

    light.position = position - Vector3(0, 0.25, 0)

    lights.append(light)


func set_power(enabled: bool) -> void:
    powered = enabled
    update_lighting()


func set_rendering_enabled(enabled: bool) -> void:
    rendering_enabled = enabled
    update_lighting()


func update_lighting() -> void:
    var active := powered and rendering_enabled

    for light in lights:
        light.visible = active

    if is_instance_valid(fixture_material):
        fixture_material.emission_enabled = powered
