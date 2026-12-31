extends "res://scripts/interaction/interactable.gd"

const SWITCH_AUDIO_PATH := "res://assets/audio/interactions/light_switch.wav"

var switch_audio: AudioStreamPlayer3D

var lights_enabled: bool = false

var lights: Array[OmniLight3D] = []
var lamp_materials: Array[StandardMaterial3D] = []

var indicator: MeshInstance3D
var indicator_material: StandardMaterial3D


func _ready() -> void:
    update_lighting()
    setup_switch_audio()


func get_interaction_prompt() -> String:
    if lights_enabled:
        return "[E] Apagar luzes"

    return "[E] Acender luzes"


func interact() -> void:
    lights_enabled = not lights_enabled

    update_lighting()

    if is_instance_valid(switch_audio):
        switch_audio.pitch_scale = randf_range(0.97, 1.03)
        switch_audio.play()

    print(
        "[Electrical] Residence lights ",
        "ON" if lights_enabled else "OFF"
    )


func update_lighting() -> void:
    for light in lights:
        if is_instance_valid(light):
            light.visible = lights_enabled

    for material in lamp_materials:
        material.emission_enabled = lights_enabled

        material.albedo_color = (
            Color("#fff1cf")
            if lights_enabled
            else Color("#929292")
        )

    if indicator_material != null:
        indicator_material.albedo_color = (
            Color("#63bf85")
            if lights_enabled
            else Color("#454545")
        )


func setup_switch_audio() -> void:
    if not ResourceLoader.exists(SWITCH_AUDIO_PATH):
        push_warning("[LightSwitchAudio] Audio unavailable")
        return

    var stream := load(SWITCH_AUDIO_PATH) as AudioStream

    if stream == null:
        return

    switch_audio = AudioStreamPlayer3D.new()
    switch_audio.name = "SwitchAudio"
    switch_audio.stream = stream

    switch_audio.volume_db = -4.0
    switch_audio.unit_size = 1.5
    switch_audio.max_distance = 8.0
    switch_audio.max_polyphony = 1

    switch_audio.doppler_tracking = (
        AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    )

    add_child(switch_audio)

# Aerovex interaction point V1
@onready var _interaction_point_setup: bool = _queue_interaction_point()

func _queue_interaction_point() -> bool:
    call_deferred("_install_interaction_point")
    return true

func _install_interaction_point() -> void:
    if not is_inside_tree() or has_node("InteractionPoint"):
        return
    var point := preload("res://scripts/ui/interaction_point.gd").new()
    point.name = "InteractionPoint"
    add_child(point)
    point.configure_point(self, "switch")
