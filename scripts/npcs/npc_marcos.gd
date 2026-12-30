extends CharacterBody3D

const ANIMATION_NAME := "SleepingIdle"

var animation_player: AnimationPlayer


func _ready() -> void:

    add_to_group("contact_shadow_actor")

    set_meta("contact_shadow_kind", "sleeping")

    for node in find_children(
        "*",
        "AnimationPlayer",
        true,
        false
    ):
        animation_player = node as AnimationPlayer
        break

    if animation_player == null:
        push_error("[NPC] Marcos animation player not found.")
        return

    if not animation_player.has_animation(ANIMATION_NAME):
        push_error("[NPC] Marcos sleeping animation not found.")
        return

    var animation := animation_player.get_animation(
        ANIMATION_NAME
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    animation_player.play(ANIMATION_NAME)
    call_deferred("_setup_sleep_audio")

    print("[NPC] Marcos initialized.")
    print("[NPC] Animation: ", ANIMATION_NAME)
    print("[NPC] Duration: ", animation.length)


func _setup_sleep_audio() -> void:

    await get_tree().process_frame

    if not is_inside_tree():
        return

    if has_node("MarcosSleepAudio"):
        return

    var stream := load(
        "res://assets/audio/npcs/marcos/marcos_sleep_breathing.wav"
    ) as AudioStreamWAV

    if stream == null:
        push_warning("[MARCOS] Sleep audio not found.")
        return

    stream = stream.duplicate() as AudioStreamWAV

    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin = 0

    stream.loop_end = roundi(
        stream.get_length() * stream.mix_rate
    )

    var audio := AudioStreamPlayer3D.new()

    audio.name = "MarcosSleepAudio"
    audio.stream = stream

    audio.volume_db = -2.0
    audio.unit_size = 1.5
    audio.max_distance = 8.0

    audio.position = Vector3(0, 0.3, 0)

    audio.attenuation_model = (
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    )

    audio.doppler_tracking = (
        AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    )

    add_child(audio)

    var skeleton := find_child(
        "Skeleton3D", true, false
    ) as Skeleton3D

    if skeleton != null:

        var head := skeleton.find_bone("head")

        if head >= 0:

            var head_position := (
                skeleton.get_bone_global_pose(head).origin
            )

            audio.global_position = (
                skeleton.to_global(head_position)
            )

    audio.play()

    print("[MARCOS] Spatial sleep audio initialized.")
