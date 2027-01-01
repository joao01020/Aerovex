extends Node3D

const VOICE_PATH := "res://assets/audio/npcs/roberto/roberto_radio_voice.wav"
const HeadTracking = preload("res://scripts/npcs/roberto_head_tracking.gd")
const VOICE_START := 18.75
@export var player_path: NodePath
@export var player_collision_mask: int = 1
@export var observe_radius := 5.0
@export var forward_sign := 1.0

var _animation_player: AnimationPlayer
var _head_tracker: SkeletonModifier3D
var _target: Node3D
var _fade: Tween

func _ready() -> void:
    add_to_group("contact_shadow_actor")
    set_meta("contact_shadow_kind", "standing")
    var model := get_node("Model")
    _animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
    var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
    if _animation_player == null or skeleton == null:
        push_error("[ROBERTO] Missing AnimationPlayer or Skeleton3D.")
        return
    var name_to_play: StringName = &""
    for clip in _animation_player.get_animation_list():
        if clip != &"RESET" and absf(_animation_player.get_animation(clip).length - 40.0) < 0.2:
            name_to_play = clip
            break
    if name_to_play == &"":
        push_error("[ROBERTO] No 40 second baked animation.")
        return
    var source := _animation_player.get_animation(name_to_play)
    var clip := source.duplicate(true) as Animation
    clip.loop_mode = Animation.LOOP_LINEAR
    var runtime := AnimationLibrary.new()
    runtime.add_animation(&"SecurityIdleRadioVoice", clip)
    _animation_player.add_animation_library(&"roberto_runtime", runtime)
    var playing := &"roberto_runtime/SecurityIdleRadioVoice"
    _animation_player.play(playing)
    _animation_player.advance(0.0)
    var head := skeleton.find_bone("head")
    var audio := load(VOICE_PATH) as AudioStreamWAV
    if audio != null and absf(audio.get_length() - 4.0) < 0.15:
        audio = audio.duplicate() as AudioStreamWAV
        audio.loop_mode = AudioStreamWAV.LOOP_DISABLED
        var voice := AudioStreamPlayer3D.new()
        voice.name = "RobertoRadioVoice"
        voice.unit_size = 2.0
        voice.max_distance = 10.0
        voice.volume_db = 0.0
        voice.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
        add_child(voice)
        if head >= 0:
            voice.global_position = skeleton.to_global(skeleton.get_bone_global_pose(head).origin)
        else:
            voice.position = Vector3(0, 1.55, 0)
        var animation_root := _animation_player.get_node(_animation_player.root_node)
        var track := clip.add_track(Animation.TYPE_AUDIO)
        clip.track_set_path(track, animation_root.get_path_to(voice))
        clip.audio_track_insert_key(track, VOICE_START, audio)
        clip.track_set_enabled(track, false)
        _animation_player.clear_caches()

        call_deferred(
            "_enable_voice_after_startup",
            clip,
            track
        )

        print("[ROBERTO] Audio track:", VOICE_START, "s")
        print("[RobertoAudio] Waiting for gameplay startup.")
    else:
        push_warning("[ROBERTO] Missing or unexpected voice WAV.")
    if head >= 0:
        var tracker := HeadTracking.new()
        tracker.name = "RobertoHeadTracking"
        tracker.npc = self
        tracker.player_animation = _animation_player
        tracker.head_index = head
        tracker.forward_sign = forward_sign
        var forward := (skeleton.global_basis.inverse() * (global_basis.z * forward_sign)).normalized()
        tracker.neutral_forward_local = (skeleton.get_bone_global_pose(head).basis.inverse() * forward).normalized()
        tracker.active = false
        tracker.influence = 0.0
        skeleton.add_child(tracker)
        _head_tracker = tracker
        _create_detection_area()
    else:
        push_warning("[ROBERTO] Head bone not found.")
    print("[ROBERTO] Ready, idle loop:", clip.length, "s")

func _create_detection_area() -> void:
    var area := Area3D.new()
    area.name = "RobertoObservationArea"
    area.collision_layer = 0
    area.collision_mask = player_collision_mask
    area.monitorable = false
    var shape := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = observe_radius
    shape.shape = sphere
    area.add_child(shape)
    add_child(area)
    area.body_entered.connect(_on_enter)
    area.body_exited.connect(_on_exit)

func _is_player(body: Node3D) -> bool:
    if not player_path.is_empty():
        return body == get_node_or_null(player_path)
    var controller := body.get_script() as Script

    if controller != null:
        if controller.resource_path == "res://scripts/player/player_controller.gd":
            return true

    return body.is_in_group("player") or body.name == &"Player"

func _on_enter(body: Node3D) -> void:
    if not _is_player(body):
        return
    _target = body
    print("[ROBERTO] Player detected.")
    _head_tracker.target = body
    _head_tracker.active = true
    if _fade != null:
        _fade.kill()
    _fade = create_tween()
    _fade.tween_property(_head_tracker, "influence", 1.0, 0.8)

func _on_exit(body: Node3D) -> void:
    if body != _target:
        return
    if _fade != null:
        _fade.kill()
    _fade = create_tween()
    _fade.tween_property(_head_tracker, "influence", 0.0, 0.8)
    _fade.tween_callback(_disable_tracking)

func _disable_tracking() -> void:
    _head_tracker.active = false
    print("[ROBERTO] Returned to surveillance.")
    _head_tracker.target = null
    _target = null


func _enable_voice_after_startup(
    clip: Animation,
    track: int
) -> void:
    var controller := get_node_or_null(
        "/root/StartupController"
    )

    while is_inside_tree():
        var loading := (
            is_instance_valid(controller)
            and bool(controller.get("is_loading"))
        )

        if not loading and not get_tree().paused:
            break

        await get_tree().create_timer(0.25, true).timeout

    if not is_inside_tree():
        return

    if not is_instance_valid(_animation_player):
        return

    # Avoid enabling the voice midway through its current gesture.
    while is_inside_tree():
        if not is_instance_valid(_animation_player):
            return

        var phase := _animation_player.current_animation_position

        if phase < VOICE_START or phase >= VOICE_START + 4.0:
            break

        await get_tree().create_timer(0.25, true).timeout

    if not is_inside_tree():
        return

    clip.track_set_enabled(track, true)
    _animation_player.clear_caches()

    print("[RobertoAudio] Voice enabled after startup.")
