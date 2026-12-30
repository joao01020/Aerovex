extends Node3D

const PUFFS = [
    Vector2(2.0, 3.1),
    Vector2(9.5, 10.6),
    Vector2(13.7, 15.0),
    Vector2(19.8, 21.0)
]

const EXHALES = [
    Vector2(3.5, 4.3),
    Vector2(11.0, 11.8),
    Vector2(15.5, 16.3),
    Vector2(21.5, 22.3)
]

const SMOKING_AUDIO_RADIUS := 3.0
const SMOKING_BURN_PATH := "res://assets/audio/npcs/augusto/cigarette_burn.wav"

var smoking_audio: AudioStreamPlayer3D
var audio_range_timer: Timer
var sound_listener: Node3D
var burn_stream: AudioStreamWAV
var last_puff_index := -1
var audio_load_failed := false

const TIP_Y := 0.040
const FILTER_Y := -0.040
const BURN_DISTANCE := 0.028285

var cigarette: MeshInstance3D
var skeleton: Skeleton3D
var player: AnimationPlayer

var cigarette_smoke: CPUParticles3D
var mouth_smoke: CPUParticles3D
var ember: StandardMaterial3D

var head_bone := -1
var burned_index := -1

var mouth_local := Vector3.ZERO
var mouth_direction_local := Vector3.ZERO
var mouth_calibrated := false


func _ready() -> void:
    var npc = get_parent()

    cigarette = npc.find_child(
        "Cigarette", true, false
    ) as MeshInstance3D

    skeleton = npc.find_child(
        "Skeleton3D", true, false
    ) as Skeleton3D

    player = npc.find_child(
        "AnimationPlayer", true, false
    ) as AnimationPlayer

    if cigarette == null or skeleton == null or player == null:
        push_warning("[Smoking] Missing NPC components.")
        set_process(false)
        return

    head_bone = skeleton.find_bone("head")

    burned_index = cigarette.find_blend_shape_by_name("Burned")

    setup_ember()

    cigarette_smoke = create_smoke(false)
    mouth_smoke = create_smoke(true)

    process_priority = 10

    print("[Smoking] Effects initialized.")


func setup_ember() -> void:
    ember = cigarette.get_active_material(1).duplicate() as StandardMaterial3D

    ember.emission_enabled = true
    ember.emission = Color(1.0, 0.18, 0.025)
    ember.emission_energy_multiplier = 0.3

    cigarette.set_surface_override_material(1, ember)


func create_smoke(from_mouth: bool) -> CPUParticles3D:
    var particles := CPUParticles3D.new()

    particles.name = "MouthSmoke" if from_mouth else "CigaretteSmoke"

    particles.emitting = false
    particles.local_coords = false
    particles.one_shot = false

    particles.amount = 28 if from_mouth else 22
    particles.lifetime = 1.4 if from_mouth else 1.5

    particles.direction = Vector3.UP
    particles.spread = 12.0

    particles.gravity = Vector3(0.025, 0.12, 0.0)

    particles.initial_velocity_min = 0.20 if from_mouth else 0.04
    particles.initial_velocity_max = 0.40 if from_mouth else 0.10

    particles.scale_amount_min = 0.7
    particles.scale_amount_max = 1.3

    var growth := Curve.new()
    growth.add_point(Vector2(0.0, 0.15))
    growth.add_point(Vector2(0.4, 0.65))
    growth.add_point(Vector2(1.0, 1.0))

    particles.scale_amount_curve = growth

    var fade := Gradient.new()
    fade.set_color(0, Color(1, 1, 1, 0))
    fade.set_color(1, Color(1, 1, 1, 0))
    fade.add_point(0.15, Color(1, 1, 1, 0.32))
    fade.add_point(0.55, Color(1, 1, 1, 0.12))

    particles.color_ramp = fade

    particles.mesh = create_smoke_mesh(from_mouth)

    particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(particles)

    return particles


func create_smoke_mesh(from_mouth: bool) -> QuadMesh:
    var material := ShaderMaterial.new()

    material.shader = preload(
        "res://scripts/npcs/smoke_particle.gdshader"
    )

    var quad := QuadMesh.new()

    quad.size = Vector2(0.16, 0.16) if from_mouth else Vector2(0.065, 0.065)
    quad.material = material

    return quad


func update_cigarette_smoke() -> void:
    var burned := 0.0

    if burned_index >= 0:
        burned = cigarette.get_blend_shape_value(burned_index)

    var tip := Vector3(
        0.0,
        TIP_Y - BURN_DISTANCE * burned,
        0.0
    )

    cigarette_smoke.global_position = cigarette.to_global(tip)
    cigarette_smoke.emitting = true


func _process(_delta: float) -> void:
    if player.current_animation != "SmokingIdle":
        cigarette_smoke.emitting = false
        mouth_smoke.emitting = false
        last_puff_index = -1
        stop_smoking_audio()
        return

    var time := player.current_animation_position

    update_cigarette_smoke()

    var intensity := 0.0

    var active_puff := -1

    for index in range(PUFFS.size()):
        var puff: Vector2 = PUFFS[index]
        if time >= puff.x and time <= puff.y:
            active_puff = index

        var rise := smoothstep(
            puff.x, puff.x + 0.3, time
        )

        var fall := 1.0 - smoothstep(
            puff.y - 0.2, puff.y + 0.2, time
        )

        intensity = maxf(intensity, rise * fall)

        if time >= puff.x + 0.35 and time <= puff.y - 0.3:
            calibrate_mouth()

    if active_puff != last_puff_index:
        last_puff_index = active_puff
        if active_puff >= 0:
            var cue: Vector2 = PUFFS[active_puff]
            play_smoking_cue(time - cue.x, cue.y - cue.x)

    ember.emission_energy_multiplier = lerpf(
        0.3, 4.0, intensity
    )

    ember.albedo_color = Color(
        0.22, 0.06, 0.025
    ).lerp(
        Color(1.0, 0.35, 0.06),
        intensity
    )

    update_mouth_smoke(time)


func calibrate_mouth() -> void:
    if head_bone < 0:
        return

    var head_pose := (
        skeleton.global_transform *
        skeleton.get_bone_global_pose(head_bone)
    )

    var filter_position := cigarette.to_global(
        Vector3(0.0, FILTER_Y, 0.0)
    )

    mouth_local = head_pose.affine_inverse() * filter_position

    mouth_direction_local = (
        head_pose.basis.inverse() *
        cigarette.global_transform.basis.y
    ).normalized()

    mouth_calibrated = true


func update_mouth_smoke(time: float) -> void:
    if not mouth_calibrated:
        return

    var head_pose := (
        skeleton.global_transform *
        skeleton.get_bone_global_pose(head_bone)
    )

    mouth_smoke.global_position = head_pose * mouth_local

    var outward := (
        head_pose.basis * mouth_direction_local
    ).normalized()

    var direction_world := (
        outward + Vector3.UP * 0.18
    ).normalized()

    mouth_smoke.direction = (
        mouth_smoke.global_transform.basis.inverse() *
        direction_world
    ).normalized()

    var exhaling := false

    for interval in EXHALES:
        if time >= interval.x and time <= interval.y:
            exhaling = true
            break

    mouth_smoke.emitting = exhaling


func smoking_listener_near() -> bool:
    if not is_instance_valid(sound_listener):
        var world := get_tree().current_scene
        if world != null:
            sound_listener = world.get_node_or_null("Player") as Node3D

    return (
        is_instance_valid(sound_listener)
        and sound_listener.global_position.distance_squared_to(
            global_position
        ) <= SMOKING_AUDIO_RADIUS * SMOKING_AUDIO_RADIUS
    )


func setup_smoking_audio() -> bool:
    if is_instance_valid(smoking_audio):
        return true
    if audio_load_failed:
        return false

    # Load only the isolated ember sound at the first audible cue.
    if not ResourceLoader.exists(SMOKING_BURN_PATH):
        audio_load_failed = true
        push_warning("[SmokingAudio] Ember WAV missing or not imported.")
        return false

    burn_stream = load(SMOKING_BURN_PATH) as AudioStreamWAV
    if burn_stream == null:
        audio_load_failed = true
        push_warning("[SmokingAudio] Invalid ember WAV.")
        return false

    smoking_audio = AudioStreamPlayer3D.new()
    smoking_audio.name = "SmokingAudio"
    smoking_audio.unit_size = 1.0
    smoking_audio.max_distance = SMOKING_AUDIO_RADIUS
    smoking_audio.max_polyphony = 1
    smoking_audio.volume_db = -6.0
    smoking_audio.attenuation_model = (
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    )
    smoking_audio.doppler_tracking = (
        AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    )
    add_child(smoking_audio)

    # This timer runs only during a sound; no new frame callback.
    audio_range_timer = Timer.new()
    audio_range_timer.name = "SmokingAudioRange"
    audio_range_timer.wait_time = 0.2
    audio_range_timer.timeout.connect(check_smoking_audio_range)
    add_child(audio_range_timer)
    smoking_audio.finished.connect(audio_range_timer.stop)

    print("[SmokingAudio] Spatial audio ready.")
    return true


func play_smoking_cue(elapsed: float, cue_duration: float) -> void:
    if not smoking_listener_near() or not setup_smoking_audio():
        return

    var pitch := burn_stream.get_length() / maxf(cue_duration, 0.01)
    var offset := maxf(elapsed, 0.0) * pitch
    if offset >= burn_stream.get_length():
        return

    smoking_audio.stop()
    smoking_audio.stream = burn_stream
    smoking_audio.pitch_scale = pitch

    var burned := 0.0
    if burned_index >= 0:
        burned = cigarette.get_blend_shape_value(burned_index)
    smoking_audio.global_position = cigarette.to_global(
        Vector3(0.0, TIP_Y - BURN_DISTANCE * burned, 0.0)
    )

    smoking_audio.play(offset)
    audio_range_timer.start()


func check_smoking_audio_range() -> void:
    if not is_instance_valid(smoking_audio):
        return
    if not smoking_audio.playing or not smoking_listener_near():
        stop_smoking_audio()


func stop_smoking_audio() -> void:
    if is_instance_valid(smoking_audio) and smoking_audio.playing:
        smoking_audio.stop()
    if is_instance_valid(audio_range_timer):
        audio_range_timer.stop()
