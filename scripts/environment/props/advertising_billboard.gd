extends Node3D

const WIDTH := 5.0
const HEIGHT := 7.0
const DEPTH := 0.12

const AD_TEXTURE_PATH := "res://assets/textures/advertising/nexus.svg"

static var _cached_ad_texture: Texture2D

static func get_ad_texture() -> Texture2D:
    if _cached_ad_texture == null:
        _cached_ad_texture = load(AD_TEXTURE_PATH) as Texture2D
    return _cached_ad_texture


func _ready() -> void:
    create_housing()
    create_display()


func create_housing() -> void:
    var housing := MeshInstance3D.new()
    housing.name = "Housing"

    var mesh := BoxMesh.new()
    mesh.size = Vector3(
        WIDTH + 0.16,
        HEIGHT + 0.16,
        DEPTH
    )

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#15171b")
    material.roughness = 0.85

    housing.mesh = mesh
    housing.material_override = material
    housing.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(housing)


func create_display() -> void:
    var display := MeshInstance3D.new()
    display.name = "LEDDisplay"

    var mesh := QuadMesh.new()
    mesh.size = Vector2(WIDTH, HEIGHT)

    var material := StandardMaterial3D.new()
    material.shading_mode = (
        BaseMaterial3D.SHADING_MODE_UNSHADED
    )
    material.albedo_texture = get_ad_texture()
    material.emission_enabled = true
    material.emission = Color.WHITE
    material.emission_texture = get_ad_texture()
    material.emission_energy_multiplier = 0.35

    display.mesh = mesh
    display.material_override = material
    display.position.z = DEPTH * 0.5 + 0.005

    display.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(display)
