extends CharacterBody3D

const IDLE_ANIMATION: StringName = &"GuitarPlayingIdle"

const PAUSE_DISTANCE := 70.0
const RESUME_DISTANCE := 55.0

var distance_paused := false
var paused_position := 0.0
var pause_started_ms := 0

const AUDIO_START_DISTANCE := 24.0
const AUDIO_STOP_DISTANCE := 27.0

var guitar_audio: AudioStreamPlayer3D
var audio_output_latency := 0.0


@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)


func _ready() -> void:
    if animation_player == null:
        push_error("[NPC] Daniel AnimationPlayer not found.")
        return

    if not animation_player.has_animation(IDLE_ANIMATION):
        push_error("[NPC] Daniel guitar animation not found.")
        print(animation_player.get_animation_list())
        return

    var animation := animation_player.get_animation(
        IDLE_ANIMATION
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    for node in find_children(
        "*", "MeshInstance3D", true, false
    ):
        var mesh := node as MeshInstance3D

        mesh.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

    animation_player.play(IDLE_ANIMATION)
    animation_player.advance(0.0)

    _setup_guitar_audio()

    var distance_timer := Timer.new()

    distance_timer.wait_time = 0.75
    distance_timer.one_shot = false

    add_child(distance_timer)

    distance_timer.timeout.connect(
        _update_animation_distance
    )

    distance_timer.start()

    _update_animation_distance()

    print("[NPC] Daniel initialized.")
    print("[NPC] Playing GuitarPlayingIdle.")
    print("[NPC] Duration: ", animation.length)


func _update_animation_distance() -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var distance_squared := (
        global_position.distance_squared_to(
            camera.global_position
        )
    )

    if not distance_paused:
        if distance_squared > PAUSE_DISTANCE * PAUSE_DISTANCE:

            paused_position = (
                animation_player.current_animation_position
            )

            pause_started_ms = Time.get_ticks_msec()

            animation_player.pause()

            distance_paused = true

    elif distance_squared < RESUME_DISTANCE * RESUME_DISTANCE:

        var elapsed := (
            float(Time.get_ticks_msec() - pause_started_ms)
            / 1000.0
        )

        var animation := animation_player.get_animation(
            IDLE_ANIMATION
        )

        var position := fposmod(
            paused_position + elapsed,
            animation.length
        )

        animation_player.play(IDLE_ANIMATION)
        animation_player.seek(position, true)

        distance_paused = false

    _update_guitar_audio(distance_squared)


func _setup_guitar_audio() -> void:

    var resource := load(
        "res://assets/audio/npcs/daniel/guitar_idle.wav"
    ) as AudioStreamWAV

    if resource == null:
        push_warning("[Daniel] Guitar audio missing.")
        return

    var stream := resource.duplicate() as AudioStreamWAV

    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD

    stream.loop_begin = 0

    stream.loop_end = roundi(
        stream.get_length() * stream.mix_rate
    )

    guitar_audio = AudioStreamPlayer3D.new()

    guitar_audio.name = "GuitarAudio"

    guitar_audio.stream = stream

    guitar_audio.position = Vector3(
        -0.06, 0.8, 0.28
    )

    guitar_audio.volume_db = -10.0

    guitar_audio.unit_size = 3.0

    guitar_audio.max_distance = 24.0

    guitar_audio.attenuation_model = (
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    )

    guitar_audio.panning_strength = 1.0

    add_child(guitar_audio)

    audio_output_latency = (
        AudioServer.get_output_latency()
    )

    print("[Daniel] Spatial guitar audio ready.")
    print("[Daniel] Audio duration: ", stream.get_length())


func _update_guitar_audio(distance_squared: float) -> void:

    if guitar_audio == null:
        return

    if (
        distance_squared
        > AUDIO_STOP_DISTANCE * AUDIO_STOP_DISTANCE
        or distance_paused
    ):

        if guitar_audio.playing:
            guitar_audio.stop()

        animation_player.speed_scale = 1.0

        return

    if not guitar_audio.playing:

        if (
            distance_squared
            <= AUDIO_START_DISTANCE * AUDIO_START_DISTANCE
        ):

            animation_player.speed_scale = 1.0

            guitar_audio.play(
                animation_player.current_animation_position
            )

        return

    # Synchronize visual animation with the
    # currently audible audio playback position.

    var length := guitar_audio.stream.get_length()

    if length <= 0.0:
        return

    var audio_phase := fposmod(
        guitar_audio.get_playback_position()
        + AudioServer.get_time_since_last_mix()
        - audio_output_latency,
        length
    )

    var animation_phase := (
        animation_player.current_animation_position
    )

    var difference := fposmod(
        audio_phase - animation_phase + length * 0.5,
        length
    ) - length * 0.5

    # Correct larger synchronization errors.

    if absf(difference) > 0.25:

        animation_player.seek(audio_phase, true)

        animation_player.speed_scale = 1.0

    else:

        # Correct small differences gradually,
        # without restarting the music.

        animation_player.speed_scale = clampf(
            1.0 + difference * 0.5,
            0.97,
            1.03
        )
