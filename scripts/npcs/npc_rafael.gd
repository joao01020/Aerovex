extends CharacterBody3D

const SOURCE_ANIMATION = &"PhoneVoiceMessage"

const TALK_ANIMATION = &"rafael_runtime/PhoneSpeaking"
const TALK_ANIMATION_2 = &"rafael_runtime/PhoneSpeaking02"
const MouthCurve2 = preload("res://scripts/npcs/rafael_mouth_curve_02.gd")
const VOICE_PATH_2 = "res://assets/audio/npcs/rafael/rafael_phone_message_02.wav"
const IDLE_ANIMATION = &"rafael_runtime/PhoneIdle"

const MouthCurve = preload(
    "res://scripts/npcs/rafael_mouth_curve.gd"
)

const VOICE_PATH = (
    "res://assets/audio/npcs/rafael/rafael_phone_message.wav"
)

const TALK_DISTANCE = 8.0
const RESET_DISTANCE = 11.0
const CONVERSATION_COOLDOWN = 0.0

const JAW_OPEN_DEGREES = 12.0
const IDLE_DURATION = 4.0

@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)

var voice: AudioStreamPlayer3D
var player_reference: Node3D

var speaking := false
var conversation_streams: Array[AudioStreamWAV] = []
var conversation_names: Array[StringName] = [TALK_ANIMATION]
var last_conversation_index := -1
var active_conversation: StringName = &""
var heard_this_visit := false

var next_conversation_time := 0
var next_player_search := 0


func _ready() -> void:

    add_to_group("contact_shadow_actor")
    set_meta("contact_shadow_kind", "standing")

    if animation_player == null:
        return

    if not animation_player.has_animation(SOURCE_ANIMATION):
        return

    if not _build_animations():
        push_warning("[RAFAEL] Animation setup failed.")
        return

    animation_player.animation_finished.connect(
        _on_animation_finished
    )

    animation_player.play(IDLE_ANIMATION)

    var timer := Timer.new()

    timer.name = "ConversationTimer"
    timer.wait_time = 0.25

    add_child(timer)

    timer.timeout.connect(_check_player)
    timer.start()

    print("[RAFAEL] Natural conversation system ready.")


func _build_animations() -> bool:

    var source := animation_player.get_animation(
        SOURCE_ANIMATION
    )

    var skeleton := find_child(
        "Skeleton3D", true, false
    ) as Skeleton3D

    if skeleton == null:
        return false

    var jaw_index := skeleton.find_bone("jaw")

    if jaw_index == -1:
        return false

    var animation_root := animation_player.get_node(
        animation_player.root_node
    )

    var jaw_path := NodePath(
        str(animation_root.get_path_to(skeleton))
        + ":jaw"
    )

    var original_track := source.find_track(
        jaw_path,
        Animation.TYPE_ROTATION_3D
    )

    var neutral := skeleton.get_bone_pose_rotation(
        jaw_index
    )

    if original_track >= 0:
        neutral = source.rotation_track_interpolate(
            original_track, 0.0
        )

    neutral = neutral.normalized()

    var direction := _jaw_direction(
        skeleton, jaw_index
    )

    var talk := source.duplicate(true) as Animation
    var idle := source.duplicate(true) as Animation

    _remove_audio_tracks(talk)
    _remove_audio_tracks(idle)

    talk.loop_mode = Animation.LOOP_NONE

    idle.length = minf(
        IDLE_DURATION,
        source.length
    )

    idle.loop_mode = Animation.LOOP_PINGPONG

    _build_jaw_track(
        talk, jaw_path, neutral, direction, true,
        MouthCurve.SAMPLES
    )

    _build_jaw_track(
        idle, jaw_path, neutral, direction, false,
        MouthCurve.SAMPLES
    )

    var stream := load(VOICE_PATH) as AudioStreamWAV

    if stream == null:
        return false

    if absf(stream.get_length() - talk.length) > 0.15:
        return false

    stream.loop_mode = AudioStreamWAV.LOOP_DISABLED

    voice = AudioStreamPlayer3D.new()

    voice.name = "RafaelPhoneVoice"
    voice.position = Vector3(0.0, 1.55, 0.0)

    voice.unit_size = 2.5
    voice.max_distance = 14.0
    voice.volume_db = 0.0

    voice.attenuation_model = (
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    )

    add_child(voice)

    conversation_streams.append(stream)

    var library := AnimationLibrary.new()

    library.add_animation(&"PhoneSpeaking", talk)
    library.add_animation(&"PhoneIdle", idle)

    var stream_two := load(VOICE_PATH_2) as AudioStreamWAV

    if stream_two != null and absf(
        stream_two.get_length() - talk.length
    ) <= 0.15:

        stream_two.loop_mode = AudioStreamWAV.LOOP_DISABLED

        var talk_two := talk.duplicate() as Animation

        _remove_audio_tracks(talk_two)

        _build_jaw_track(
            talk_two, jaw_path, neutral, direction, true,
            MouthCurve2.SAMPLES
        )

        conversation_streams.append(stream_two)

        library.add_animation(
            &"PhoneSpeaking02", talk_two
        )

        conversation_names.append(TALK_ANIMATION_2)

    else:
        push_warning("[RAFAEL] Second voice unavailable; using first.")

    animation_player.stop()

    animation_player.add_animation_library(
        &"rafael_runtime", library
    )

    return true


func _jaw_direction(
    skeleton: Skeleton3D,
    jaw_index: int
) -> float:

    var rest := skeleton.get_bone_global_rest(
        jaw_index
    )

    var axis := (
        skeleton.global_transform.basis
        * rest.basis.x
    ).normalized()

    var tongue_index := skeleton.find_bone(
        "tongue00"
    )

    var lever := rest.basis.y

    if tongue_index >= 0:

        lever = (
            skeleton.get_bone_global_rest(
                tongue_index
            ).origin
            - rest.origin
        )

    lever = (
        skeleton.global_transform.basis
        * lever
    )

    var movement := axis.cross(lever)

    return (
        1.0
        if movement.dot(Vector3.DOWN) >= 0.0
        else -1.0
    )


func _remove_audio_tracks(
    animation: Animation
) -> void:

    for i in range(
        animation.get_track_count() - 1,
        -1,
        -1
    ):

        if animation.track_get_type(i) == Animation.TYPE_AUDIO:

            animation.remove_track(i)


func _build_jaw_track(
    animation: Animation,
    jaw_path: NodePath,
    neutral: Quaternion,
    direction: float,
    animate_mouth: bool,
    mouth_samples: Array
) -> void:

    var old_track := animation.find_track(
        jaw_path,
        Animation.TYPE_ROTATION_3D
    )

    if old_track >= 0:
        animation.remove_track(old_track)

    var track := animation.add_track(
        Animation.TYPE_ROTATION_3D
    )

    animation.track_set_path(track, jaw_path)

    animation.rotation_track_insert_key(
        track, 0.0, neutral
    )

    if animate_mouth:

        for i in range(mouth_samples.size()):

            var time := float(i) / MouthCurve.FPS

            if time < 8.0 or time > 16.0:
                continue

            var strength := float(
                mouth_samples[i]
            )

            var angle := deg_to_rad(
                JAW_OPEN_DEGREES
                * strength
                * direction
            )

            var rotation := Quaternion(
                Vector3.RIGHT,
                angle
            )

            animation.rotation_track_insert_key(
                track,
                time,
                (neutral * rotation).normalized()
            )

    animation.rotation_track_insert_key(
        track,
        animation.length,
        neutral
    )


func _find_player() -> Node3D:

    var player := get_tree().get_first_node_in_group(
        &"player"
    ) as Node3D

    if player != null:
        return player

    var world := get_tree().current_scene

    if world == null:
        return null

    for node in world.find_children(
        "*", "CharacterBody3D", true, false
    ):

        var script = node.get_script()

        if script != null:

            if script.resource_path.ends_with(
                "/player_controller.gd"
            ):

                return node as Node3D

    return null


func _check_player() -> void:

    var now := Time.get_ticks_msec()

    if not is_instance_valid(player_reference):

        if now < next_player_search:
            return

        next_player_search = now + 2000

        player_reference = _find_player()

        if player_reference == null:
            return

    var distance_squared := global_position.distance_squared_to(
        player_reference.global_position
    )

    if distance_squared > RESET_DISTANCE * RESET_DISTANCE:

        if heard_this_visit:
            print(
                "[RAFAEL] Player left conversation area: ",
                sqrt(distance_squared),
                " meters."
            )
            print("[RAFAEL] Next conversation unlocked.")

        heard_this_visit = false
        return

    if speaking or heard_this_visit:
        return

    if now < next_conversation_time:
        return

    if distance_squared <= TALK_DISTANCE * TALK_DISTANCE:

        _start_conversation()


func _start_conversation() -> void:

    if last_conversation_index + 1 >= conversation_names.size():
        return

    speaking = true
    heard_this_visit = true

    last_conversation_index += 1

    active_conversation = conversation_names[
        last_conversation_index
    ]

    animation_player.play(
        active_conversation, 0.15
    )

    voice.stop()

    voice.stream = conversation_streams[
        last_conversation_index
    ]

    voice.play(0.0)

    print("[RAFAEL] Audio started: ", voice.playing)

    print("[RAFAEL] Conversation started: ", active_conversation)


func _on_animation_finished(
    animation_name: StringName
) -> void:

    if animation_name != active_conversation:
        return

    speaking = false

    next_conversation_time = (
        Time.get_ticks_msec()
        + int(CONVERSATION_COOLDOWN * 1000.0)
    )

    if is_instance_valid(voice):
        voice.stop()

    animation_player.play(
        IDLE_ANIMATION, 0.15
    )

    print("[RAFAEL] Conversation finished. Silent idle.")

    if last_conversation_index + 1 >= conversation_names.size():

        var timer := get_node_or_null(
            "ConversationTimer"
        ) as Timer

        if timer != null:
            timer.stop()

        print("[RAFAEL] All conversations completed.")
        print("[RAFAEL] Permanent silent idle.")
