extends Node3D

const START_PATH := \
    "res://assets/audio/drone/drone_motor_start.wav"

const LOOP_PATH := \
    "res://assets/audio/drone/drone_acceleration_loop.wav"

const DAMAGED_PATH := "res://assets/audio/drone/drone_motor_damaged_loop.wav"

@export var hearing_distance: float = 30.0
@export var muted: bool = false

const UPDATE_INTERVAL := 0.05

const MIN_PITCH := 0.65
const MAX_PITCH := 1.50

const MIN_VOLUME := -18.0
const MAX_VOLUME := -3.0

var aircraft: Node

var startup: AudioStreamPlayer3D
var rotor: AudioStreamPlayer3D
var damaged_motor: AudioStreamPlayer3D
var crash_effects: Node
var active_damage_emitter: Node3D

var was_powered := false
var arm_age := 0.0


func _ready() -> void:
    aircraft = get_parent()
    crash_effects = aircraft.get_node_or_null("CrashEffects")
    initialize_damaged_audio()

    if not ResourceLoader.exists(LOOP_PATH):
        push_warning("[DroneAudio] Motor loop unavailable")
        start_audio_timer()
        return

    var loop_stream := load(LOOP_PATH) as AudioStreamWAV

    if loop_stream == null:
        push_warning("[DroneAudio] Invalid motor loop")
        start_audio_timer()
        return

    loop_stream = loop_stream.duplicate() as AudioStreamWAV

    loop_stream.loop_begin = 0
    loop_stream.loop_end = roundi(
        loop_stream.get_length() * loop_stream.mix_rate
    )
    loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD

    rotor = create_player("RotorAudio")
    rotor.stream = loop_stream
    rotor.volume_db = -60.0
    rotor.pitch_scale = MIN_PITCH

    startup = create_player("MotorStartup")

    if ResourceLoader.exists(START_PATH):
        var start_stream := load(START_PATH) as AudioStreamWAV

        if start_stream != null:
            start_stream = start_stream.duplicate() as AudioStreamWAV
            start_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
            startup.stream = start_stream

    start_audio_timer()

    print("[DroneAudio] Dynamic motor audio initialized")


func start_audio_timer() -> void:
    if not is_instance_valid(rotor) and not is_instance_valid(damaged_motor):
        return

    # One shared 20 Hz timer, not an additional timer for the damage layer.
    var timer := Timer.new()
    timer.name = "MotorAudioTimer"
    timer.wait_time = UPDATE_INTERVAL
    timer.timeout.connect(update_motor_audio)

    add_child(timer)
    timer.start()


func initialize_damaged_audio() -> void:
    if not ResourceLoader.exists(DAMAGED_PATH):
        push_warning("[DroneAudio] Damaged motor loop unavailable")
        return

    var stream := load(DAMAGED_PATH) as AudioStreamWAV
    if stream == null:
        push_warning("[DroneAudio] Invalid damaged motor loop")
        return

    stream = stream.duplicate() as AudioStreamWAV
    stream.loop_begin = 0
    stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD

    damaged_motor = create_player("DamagedMotorAudio")
    damaged_motor.stream = stream
    damaged_motor.volume_db = -60.0


func create_player(player_name: String) -> AudioStreamPlayer3D:
    var player := AudioStreamPlayer3D.new()

    player.name = player_name
    player.unit_size = 4.0
    player.max_distance = hearing_distance
    player.max_polyphony = 1

    player.attenuation_model = \
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE

    add_child(player)

    return player


func update_motor_audio() -> void:
    var power := clampf(
        float(aircraft.call("get_audio_motor_power")),
        0.0,
        1.0
    )

    var powered := power > 0.01 and not muted

    update_damaged_motor_audio(power, powered)

    # The damage layer remains available even if the regular loop is missing.
    if not is_instance_valid(rotor):
        return

    if not powered:
        was_powered = false
        arm_age = 0.0

        fade_out_player(startup)
        fade_out_player(rotor)

        rotor.pitch_scale = lerpf(
            rotor.pitch_scale,
            MIN_PITCH,
            0.25
        )

        return

    if not was_powered:
        was_powered = true
        arm_age = 0.0

        startup.stop()
        rotor.stop()

        if startup.stream != null:
            startup.volume_db = -8.0
            startup.play()

    arm_age += UPDATE_INTERVAL

    var start_delay := 0.0

    if startup.stream != null:
        start_delay = minf(
            0.8,
            startup.stream.get_length() * 0.65
        )

    if not rotor.playing:
        if arm_age >= start_delay or power > 0.3:
            rotor.volume_db = -60.0
            rotor.pitch_scale = lerpf(
                MIN_PITCH,
                MAX_PITCH,
                power
            )
            rotor.play()

    if rotor.playing:
        fade_out_player(startup)

        var target_pitch := lerpf(
            MIN_PITCH,
            MAX_PITCH,
            power
        )

        var target_volume := lerpf(
            MIN_VOLUME,
            MAX_VOLUME,
            power
        )

        rotor.pitch_scale = lerpf(
            rotor.pitch_scale,
            target_pitch,
            0.25
        )

        rotor.volume_db = lerpf(
            rotor.volume_db,
            target_volume,
            0.25
        )


func update_damaged_motor_audio(power: float, powered: bool) -> void:
    if not is_instance_valid(damaged_motor):
        return

    if not powered or not is_instance_valid(crash_effects):
        fade_out_player(damaged_motor)
        return

    # Reuse the existing four smoke emitters, including their actual severity.
    # Play only the worst smoking motor rather than up to four separate loops.
    var strongest := 0.0
    var source: Node3D
    for smoke in crash_effects.smoke_emitters:
        if not is_instance_valid(smoke) or not smoke.emitting:
            continue

        var severity: float = smoke.damage_severity
        if severity > strongest:
            strongest = severity
            source = smoke

    if source == null:
        fade_out_player(damaged_motor)
        return

    # Positional audio follows the motor as the drone moves.
    # The transform is updated only when the worst motor changes.
    if active_damage_emitter != source:
        active_damage_emitter = source
        damaged_motor.position = to_local(source.global_position)

    var target_volume := lerpf(-19.0, -3.0, strongest) + lerpf(-5.0, 0.0, power)
    var target_pitch := lerpf(0.85, 1.15, power) * lerpf(1.0, 0.89, strongest)

    if not damaged_motor.playing:
        damaged_motor.volume_db = target_volume - 12.0
        damaged_motor.pitch_scale = target_pitch
        damaged_motor.play()

    damaged_motor.volume_db = lerpf(damaged_motor.volume_db, target_volume, 0.30)
    damaged_motor.pitch_scale = lerpf(damaged_motor.pitch_scale, target_pitch, 0.25)


func fade_out_player(player: AudioStreamPlayer3D) -> void:
    if not player.playing:
        return

    player.volume_db = move_toward(
        player.volume_db,
        -60.0,
        100.0 * UPDATE_INTERVAL
    )

    if player.volume_db <= -59.0:
        player.stop()
