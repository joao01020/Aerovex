extends Node3D

const PANEL_WIDTH := 5.0
const PANEL_HEIGHT := 7.0
const PANEL_BOTTOM := 3.4
const PANEL_DEPTH := 0.16

const AD_TEXTURE_PATH := "res://assets/textures/advertising/nexus.svg"
const DISPLAY_SHADER = preload(
    "res://assets/shaders/advertising/viela_after_dark.gdshader"
)


func _ready() -> void:
    _create_support()
    _create_panel()


func _create_support() -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#22252b")
    material.metallic = 0.65
    material.roughness = 0.45

    for side in [-1.0, 1.0]:
        var post := MeshInstance3D.new()
        post.name = "SupportPost"

        var mesh := BoxMesh.new()
        mesh.size = Vector3(0.20, 4.0, 0.20)

        post.mesh = mesh
        post.material_override = material
        post.position = Vector3(
            side * (PANEL_WIDTH * 0.35),
            2.0,
            -0.20
        )
        post.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )
        add_child(post)

    var crossbar := MeshInstance3D.new()
    crossbar.name = "SupportCrossbar"

    var bar_mesh := BoxMesh.new()
    bar_mesh.size = Vector3(PANEL_WIDTH * 0.85, 0.18, 0.22)

    crossbar.mesh = bar_mesh
    crossbar.material_override = material
    crossbar.position = Vector3(0, PANEL_BOTTOM, -0.20)
    crossbar.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )
    add_child(crossbar)


func _create_panel() -> void:
    var housing := MeshInstance3D.new()
    housing.name = "Housing"

    var housing_mesh := BoxMesh.new()
    housing_mesh.size = Vector3(
        PANEL_WIDTH + 0.12,
        PANEL_HEIGHT + 0.12,
        PANEL_DEPTH
    )

    housing.mesh = housing_mesh
    housing.position.y = PANEL_BOTTOM + PANEL_HEIGHT * 0.5

    var housing_material := StandardMaterial3D.new()
    housing_material.albedo_color = Color("#111318")
    housing.material_override = housing_material
    housing.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )
    add_child(housing)

    var display := MeshInstance3D.new()
    display.name = "LEDDisplay"

    var quad := QuadMesh.new()
    quad.size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)

    var material := ShaderMaterial.new()
    material.shader = DISPLAY_SHADER

    for i in range(1, 4):
        var texture_path := (
            "res://assets/textures/advertising/viela/scene_%02d.png" % i
        )
        var texture := load(texture_path) as Texture2D

        if texture == null:
            push_warning("[VIELA] Missing texture: " + texture_path)
            continue

        material.set_shader_parameter(
            "scene_%02d" % i,
            texture
        )

    display.mesh = quad
    display.material_override = material
    display.position = Vector3(
        0,
        PANEL_BOTTOM + PANEL_HEIGHT * 0.5,
        PANEL_DEPTH * 0.5 + 0.005
    )
    display.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )
    add_child(display)
