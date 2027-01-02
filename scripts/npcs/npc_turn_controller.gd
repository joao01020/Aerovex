extends RefCounted

var enabled: bool = false
var finished: bool = true

var player: AnimationPlayer
var turns: Array[Dictionary] = []

var active_turn: Dictionary = {}
var elapsed: float = 0.0
var initial_angle: float = 0.0
var target_delta: float = 0.0


func configure(
    npc: Node3D,
    animation_player: AnimationPlayer
) -> void:

    player = animation_player

    var skeleton := npc.find_child(
        "Skeleton3D", true, false
    ) as Skeleton3D

    if skeleton == null:
        return

    var hips := skeleton.find_bone("mixamorig_Hips")

    if hips < 0:
        return

    var parent_to_body := (
        npc.global_transform.affine_inverse()
        * skeleton.global_transform
    )

    var parent := skeleton.get_bone_parent(hips)

    if parent >= 0:
        parent_to_body *= skeleton.get_bone_global_rest(parent)

    var orientation := parent_to_body.basis.orthonormalized()

    var library := player.get_animation_library("")

    if library == null:
        return

    var sources := {
        "TurnLeft": "turn_left.tres",
        "TurnRight": "turn_right.tres"
    }

    for name in sources:
        var path := (
            "res://assets/npcs/npc_004/animations/"
            + str(sources[name])
        )

        var animation := load(path) as Animation

        if animation == null:
            continue

        var data := _prepare_turn(
            animation,
            orientation,
            parent_to_body
        )

        if data.is_empty():
            continue

        var clip := data["animation"] as Animation

        if library.has_animation(name):
            library.remove_animation(name)

        library.add_animation(name, clip)

        data["name"] = name
        turns.append(data)

        print(
            "[NPC Turn] ", name,
            " angle=", rad_to_deg(float(data["angle"])),
            " duration=", clip.length
        )

    enabled = turns.size() == 2

    if enabled:
        player.callback_mode_process = (
            AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
        )


func _prepare_turn(
    source: Animation,
    orientation: Basis,
    parent_transform: Transform3D
) -> Dictionary:

    var clip := source.duplicate(true) as Animation

    var times := PackedFloat32Array()
    var angles := PackedFloat32Array()

    for track in range(clip.get_track_count()):
        if not str(clip.track_get_path(track)).ends_with(
            ":mixamorig_Hips"
        ):
            continue

        if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
            continue

        var count := clip.track_get_key_count(track)

        if count < 2:
            continue

        var first: Quaternion = clip.track_get_key_value(track, 0)
        var previous: float = 0.0

        for key in range(count):
            var value: Quaternion = clip.track_get_key_value(track, key)

            var relative := (
                orientation
                * Basis(value)
                * Basis(first).inverse()
                * orientation.inverse()
            )

            var forward := relative * Vector3(0, 0, 1)

            var raw_angle := atan2(forward.x, forward.z)
            var yaw := previous + angle_difference(previous, raw_angle)

            times.append(clip.track_get_key_time(track, key))
            angles.append(yaw)

            previous = yaw

            # Retirar o giro incorporado no quadril.
            # O giro sera aplicado pelo CharacterBody3D.
            var corrected := (
                orientation.inverse()
                * Basis(Vector3.UP, -yaw)
                * orientation
                * Basis(value)
            ).orthonormalized()

            clip.track_set_key_value(
                track,
                key,
                corrected.get_rotation_quaternion()
            )

        break

    if angles.size() < 2:
        return {}

    var total_angle := angles[angles.size() - 1]

    if absf(total_angle) < deg_to_rad(20.0):
        push_warning("[NPC Turn] Insufficient rotation.")
        return {}

    var data := {
        "animation": clip,
        "times": times,
        "angles": angles,
        "angle": total_angle
    }

    # Corrigir a posicao do quadril para acompanhar
    # o giro fisico sem acumular deslocamento.
    for track in range(clip.get_track_count()):
        if not str(clip.track_get_path(track)).ends_with(
            ":mixamorig_Hips"
        ):
            continue

        if clip.track_get_type(track) != Animation.TYPE_POSITION_3D:
            continue

        var count := clip.track_get_key_count(track)

        if count < 2:
            continue

        var first_position: Vector3 = clip.track_get_key_value(track, 0)
        var last_position: Vector3 = clip.track_get_key_value(track, count - 1)

        var drift := parent_transform.basis * (
            last_position - first_position
        )

        drift.y = 0.0

        for key in range(count):
            var time := clip.track_get_key_time(track, key)
            var value: Vector3 = clip.track_get_key_value(track, key)

            var ratio := clampf(time / clip.length, 0.0, 1.0)
            var yaw := _sample(data, time)

            var body_position := (
                parent_transform * value
                - drift * ratio
            )

            body_position = (
                Basis(Vector3.UP, -yaw) * body_position
            )

            var corrected_position := (
                parent_transform.affine_inverse()
                * body_position
            )

            clip.track_set_key_value(
                track, key, corrected_position
            )

    clip.loop_mode = Animation.LOOP_NONE

    return data


func _sample(data: Dictionary, time: float) -> float:
    var times: PackedFloat32Array = data["times"]
    var angles: PackedFloat32Array = data["angles"]

    if time <= times[0]:
        return angles[0]

    for i in range(1, times.size()):
        if time <= times[i]:
            var weight := inverse_lerp(
                times[i - 1], times[i], time
            )

            return lerpf(
                angles[i - 1], angles[i], weight
            )

    return angles[angles.size() - 1]


func begin(current_angle: float, desired_delta: float) -> bool:
    if not enabled:
        return false

    for data in turns:
        var recorded_angle := float(data["angle"])

        if signf(recorded_angle) != signf(desired_delta):
            continue

        active_turn = data
        initial_angle = current_angle

        target_delta = signf(desired_delta) * minf(
            absf(desired_delta),
            absf(recorded_angle)
        )

        elapsed = 0.0
        finished = false

        player.speed_scale = 1.0
        player.play(str(data["name"]), 0.15)
        player.advance(0.0)

        return true

    return false


func step(delta: float) -> float:
    var clip := active_turn["animation"] as Animation

    var remaining := maxf(clip.length - elapsed, 0.0)
    var step_time := minf(delta, remaining)

    elapsed += step_time

    player.advance(step_time)

    var recorded := _sample(active_turn, elapsed)

    var progress := recorded / float(active_turn["angle"])

    if elapsed >= clip.length - 0.0001:
        finished = true
        return initial_angle + target_delta

    return initial_angle + target_delta * progress
