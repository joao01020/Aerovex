extends Node3D

const EYE_SHADER = preload(
    "res://assets/shaders/environment/hacker_eye.gdshader"
)

const MUSIC_BUS := &"NightclubMusic"
const UPDATE_DISTANCE := 25.0

var screen_material: ShaderMaterial
var spectrum: AudioEffectSpectrumAnalyzerInstance
var screen: MeshInstance3D

var bass_level := 0.0
var treble_level := 0.0


func _ready() -> void:
    create_display()

    var timer := Timer.new()
    timer.wait_time = 0.05
    timer.timeout.connect(update_display)

    add_child(timer)
    timer.start()

    print("[PulseEye] Digital display initialized.")


func create_display() -> void:
    var housing_material := StandardMaterial3D.new()
    housing_material.albedo_color = Color("#090a0c")
    housing_material.roughness = 0.85

    var housing_mesh := BoxMesh.new()
    housing_mesh.size = Vector3(2.68, 1.54, 0.08)
    housing_mesh.material = housing_material

    var housing := MeshInstance3D.new()
    housing.mesh = housing_mesh
    housing.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(housing)

    screen_material = ShaderMaterial.new()
    screen_material.shader = EYE_SHADER

    var screen_mesh := QuadMesh.new()
    screen_mesh.size = Vector2(2.60, 1.4625)
    screen_mesh.material = screen_material

    screen = MeshInstance3D.new()
    screen.name = "DigitalEye"
    screen.mesh = screen_mesh
    screen.position.z = 0.042

    screen.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(screen)

    var body := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = housing_mesh.size
    collider.shape = shape

    body.add_child(collider)
    add_child(body)


func connect_spectrum() -> void:
    var bus := AudioServer.get_bus_index(MUSIC_BUS)

    if bus < 0:
        return

    for index in range(
        AudioServer.get_bus_effect_count(bus)
    ):
        var effect := AudioServer.get_bus_effect(
            bus, index
        )

        if effect is AudioEffectSpectrumAnalyzer:
            spectrum = AudioServer.get_bus_effect_instance(
                bus, index
            ) as AudioEffectSpectrumAnalyzerInstance

            return

    var analyzer := AudioEffectSpectrumAnalyzer.new()

    analyzer.fft_size = (
        AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
    )

    # Insert before the existing acoustic low-pass filter.
    AudioServer.add_bus_effect(bus, analyzer, 0)

    spectrum = AudioServer.get_bus_effect_instance(
        bus, 0
    ) as AudioEffectSpectrumAnalyzerInstance

    print("[PulseEye] Shared spectrum analyzer connected.")


func update_display() -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    if camera.global_position.distance_squared_to(
        global_position
    ) > UPDATE_DISTANCE * UPDATE_DISTANCE:
        return

    if not camera.is_position_in_frustum(global_position):
        return

    if not is_instance_valid(spectrum):
        connect_spectrum()

    if not is_instance_valid(spectrum):
        return

    var low := spectrum.get_magnitude_for_frequency_range(
        35.0, 130.0
    ).length()

    var high := spectrum.get_magnitude_for_frequency_range(
        4000.0, 12000.0
    ).length()

    bass_level = lerpf(
        bass_level,
        clampf(low * 6.0, 0.0, 1.0),
        0.45
    )

    treble_level = lerpf(
        treble_level,
        clampf(high * 12.0, 0.0, 1.0),
        0.35
    )

    screen_material.set_shader_parameter(
        "bass", bass_level
    )

    screen_material.set_shader_parameter(
        "treble", treble_level
    )
