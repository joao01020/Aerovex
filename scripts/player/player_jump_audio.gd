extends AudioStreamPlayer3D

const TAKEOFF_PATH := \
    "res://assets/audio/player/jump_takeoff_pavement.wav"

const LANDING_PATH := \
    "res://assets/audio/player/jump_landing_pavement.wav"

var takeoff_sound: AudioStream
var landing_sound: AudioStream
var grass_landing_sound: AudioStream

const GRASS_LANDING_PATH := "res://assets/audio/player/jump_landing_grass.wav"


func _ready() -> void:
    if ResourceLoader.exists(TAKEOFF_PATH):
        takeoff_sound = load(TAKEOFF_PATH) as AudioStream

    if ResourceLoader.exists(LANDING_PATH):
        landing_sound = load(LANDING_PATH) as AudioStream

    if ResourceLoader.exists(GRASS_LANDING_PATH):
        grass_landing_sound = load(
            GRASS_LANDING_PATH
        ) as AudioStream

    unit_size = 2.0
    max_distance = 12.0
    max_polyphony = 1

    print("[PlayerJumpAudio] Initialized")


func play_takeoff() -> void:
    if takeoff_sound == null:
        return

    stream = takeoff_sound
    pitch_scale = randf_range(0.96, 1.04)
    volume_db = -2.0

    play()


func play_landing(fall_speed: float) -> void:
    var selected_sound := landing_sound
    var footsteps := get_parent().get_node_or_null("Footsteps")

    if (
        grass_landing_sound != null
        and is_instance_valid(footsteps)
        and footsteps.has_method("is_grass_surface")
        and bool(footsteps.call("is_grass_surface"))
    ):
        selected_sound = grass_landing_sound

    if selected_sound == null:
        return

    var intensity := clampf(
        inverse_lerp(1.25, 6.5, fall_speed),
        0.0,
        1.0
    )

    stream = selected_sound
    pitch_scale = randf_range(0.95, 1.05)
    volume_db = lerpf(-5.0, 0.0, intensity)

    play()
