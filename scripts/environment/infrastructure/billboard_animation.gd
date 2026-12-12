extends Node3D

const DISPLAY_SHADER = preload(
    "res://assets/shaders/environment/billboard_display.gdshader"
)

const BRAND_DURATION := 15.0
const RAIN_DURATION := 10.0
const CUBE_DURATION := 10.0
const CYCLE_DURATION := 35.0

const BRAND_COLOR := Color("#f4f5f7")
const SUBTITLE_COLOR := Color("#81d9b0")

var display_material := ShaderMaterial.new()

var letters: Array[Label3D] = []
var letter_indices: Array[int] = []
var subtitles: Array[Label3D] = []

var elapsed := 0.0
var update_timer := 0.0


func _ready() -> void:
    display_material.shader = DISPLAY_SHADER

    for side in [-1.0, 1.0]:
        create_face(side)

    update_animation()

    print("[BillboardAnimation] Display cycle initialized.")


func create_face(side: float) -> void:
    var face := Node3D.new()
    add_child(face)

    face.position = Vector3(0, 4.35, side * 0.205)

    if side < 0.0:
        face.rotation.y = PI

    var quad := QuadMesh.new()
    quad.size = Vector2(7.8, 3.3)
    quad.material = display_material

    var visual := MeshInstance3D.new()
    visual.mesh = quad
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    face.add_child(visual)

    var brand := "HURTIP"

    for i in range(brand.length()):
        var letter := create_label(
            face,
            brand.substr(i, 1),
            Vector3((float(i) - 2.5) * 0.98, 0.30, 0.012),
            160,
            0.009,
            BRAND_COLOR
        )

        letters.append(letter)
        letter_indices.append(i)

    var subtitle := create_label(
        face,
        "OPEN SOURCE",
        Vector3(0, -0.80, 0.012),
        64,
        0.005,
        SUBTITLE_COLOR
    )

    subtitles.append(subtitle)


func create_label(
    parent: Node3D,
    value: String,
    position_value: Vector3,
    font_size_value: int,
    pixel_size_value: float,
    color: Color
) -> Label3D:
    var label := Label3D.new()

    label.text = value
    label.font_size = font_size_value
    label.pixel_size = pixel_size_value
    label.modulate = color
    label.outline_size = 0
    label.shaded = false

    parent.add_child(label)
    label.position = position_value

    return label


func _process(delta: float) -> void:
    elapsed = fposmod(elapsed + delta, CYCLE_DURATION)

    update_timer += delta

    if update_timer < 1.0 / 30.0:
        return

    update_timer = 0.0
    update_animation()


func update_animation() -> void:
    var mode := 0
    var local_time := elapsed
    var duration := BRAND_DURATION

    if elapsed >= BRAND_DURATION + RAIN_DURATION:
        mode = 2
        local_time -= BRAND_DURATION + RAIN_DURATION
        duration = CUBE_DURATION

    elif elapsed >= BRAND_DURATION:
        mode = 1
        local_time -= BRAND_DURATION
        duration = RAIN_DURATION

    var fade_in := smoothstep(0.0, 0.6, local_time)

    var fade_out := 1.0 - smoothstep(
        duration - 0.7,
        duration,
        local_time
    )

    var brightness := fade_in * fade_out

    display_material.set_shader_parameter("display_mode", mode)
    display_material.set_shader_parameter("animation_time", local_time)
    display_material.set_shader_parameter("brightness", brightness)

    for i in range(letters.size()):
        var letter := letters[i]
        letter.visible = mode == 0

        if mode != 0:
            continue

        var delay := float(letter_indices[i]) * 0.16

        var progress := clampf(
            (local_time - delay) / 0.65,
            0.0,
            1.0
        )

        var eased := 1.0 - pow(1.0 - progress, 3.0)

        letter.position.y = 0.30 + (1.0 - eased) * 0.55
        letter.scale.y = lerpf(0.15, 1.0, eased)

        var color := BRAND_COLOR
        color.a = progress * fade_out

        letter.modulate = color

    for subtitle in subtitles:
        subtitle.visible = mode == 0

        if mode != 0:
            continue

        var color := SUBTITLE_COLOR

        color.a = smoothstep(
            1.3, 2.1, local_time
        ) * fade_out

        subtitle.modulate = color
