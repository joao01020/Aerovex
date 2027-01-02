extends RefCounted

# Animation time is accumulated only while evaluation is enabled.
# Motion and gameplay timers stay independent of the animation LOD.
const CHECK_INTERVAL := 0.25

var actor: Node3D
var player: AnimationPlayer

var accumulated: float = 0.0
var check_elapsed: float = CHECK_INTERVAL
var interval: float = 0.0
var suspended: bool = false
var allow_suspend: bool = false

var last_animation: StringName = &""
var last_level: String = ""
var audit: bool = false
var disabled: bool = false


func configure(
    target: Node3D,
    animation_player: AnimationPlayer
) -> void:
    actor = target
    player = animation_player

    audit = "--audit-npc-lod" in OS.get_cmdline_user_args()
    disabled = "--disable-npc-animation-lod" in OS.get_cmdline_user_args()

    player.callback_mode_process = (
        AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    )
    reset_elapsed()


func reset_elapsed() -> void:
    accumulated = 0.0
    last_animation = &""
    check_elapsed = CHECK_INTERVAL


func tick(delta: float, force_full: bool = false) -> void:
    if not is_instance_valid(player) or not is_instance_valid(actor):
        return

    if not player.is_playing():
        accumulated = 0.0
        return

    check_elapsed += delta

    if check_elapsed >= CHECK_INTERVAL:
        check_elapsed = 0.0
        _update_level()

    var full := disabled or force_full
    var pause_evaluation := suspended and allow_suspend and not full
    var level := "FULL"
    if pause_evaluation:
        level = "SUSPENDED"
    elif not full and interval > 0.0:
        level = str(roundi(1.0 / interval)) + " Hz"

    if audit and last_level != level:
        print("[NPC LOD] ", actor.name, " | ", level)
    last_level = level

    if pause_evaluation:
        # Do not accumulate a backlog of animation time while hidden.
        accumulated = 0.0
        last_animation = &""
        return

    var animation := StringName(player.current_animation)
    var changed := animation != last_animation

    if changed:
        last_animation = animation
        accumulated = 0.0

    accumulated += delta

    # Do not delay a non-looping clip's completion past the next tick.
    # In particular, Davi's repetitions are driven by animation_finished.
    var finish_due := false
    var clip := player.get_animation(animation)
    if clip != null and clip.loop_mode == Animation.LOOP_NONE:
        var speed := absf(player.get_playing_speed())
        if speed > 0.0:
            var remaining := (
                clip.length - player.current_animation_position
                if player.get_playing_speed() >= 0.0
                else player.current_animation_position
            )
            finish_due = remaining <= accumulated * speed + 0.00001

    if full or changed or finish_due or accumulated >= interval:
        var elapsed := accumulated
        accumulated = 0.0
        player.advance(elapsed)


func _update_level() -> void:
    var camera := actor.get_viewport().get_camera_3d()
    var next_interval: float = 0.0
    var next_suspended: bool = false

    if camera != null and not disabled:
        var distance := camera.global_position.distance_to(
            actor.global_position
        )

        var visible_in_camera := camera.is_position_in_frustum(
            actor.global_position + Vector3.UP * 0.7
        )

        if distance > 60.0:
            next_interval = 1.0 / 5.0
        elif distance > 30.0:
            next_interval = 1.0 / 15.0
        elif distance > 15.0:
            next_interval = 1.0 / 30.0

        if distance > 20.0 and not visible_in_camera:
            next_interval = maxf(next_interval, 1.0 / 5.0)

        if allow_suspend:
            # Hysteresis avoids repeated pauses near a distance boundary.
            var far_limit := 50.0 if suspended else 60.0
            var hidden_limit := 30.0 if suspended else 40.0
            next_suspended = (
                distance > far_limit
                or (distance > hidden_limit and not visible_in_camera)
            )

    if suspended != next_suspended:
        accumulated = 0.0
        last_animation = &""

    suspended = next_suspended
    interval = next_interval
