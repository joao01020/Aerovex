extends Node3D

const MUSIC_PATH := "res://assets/audio/nightclub/pulse_trap_atlanta.mp3"

const MUSIC_BUS := &"NightclubMusic"

const CLUB_CENTER := Vector3(0.0, 0.0, 31.0)
const CLUB_WIDTH := 10.117
const CLUB_DEPTH := 9.041
const CLUB_HEIGHT := 12.0

const INSIDE_CUTOFF := 20000.0
const OUTSIDE_CUTOFF := 400.0

const INSIDE_VOLUME := 4.0
const OUTSIDE_VOLUME := -3.0

const HEARING_DISTANCE := 45.0
const EXTRA_MUSIC_ZONE_CENTER := Vector3(
    -0.109, 0.200, 36.384
)

const EXTRA_MUSIC_ZONE_RADIUS := 2.5

const ACOUSTIC_BLEND_OUTSIDE := 1.2
const ACOUSTIC_BLEND_INSIDE := 0.6

const ACOUSTIC_ENTER_TIME := 0.35
const ACOUSTIC_EXIT_TIME := 0.65

const OUTDOOR_FULL_SOUND_CENTER := Vector3(
    -2.089, 1.117, 39.669
)

const OUTDOOR_FULL_SOUND_RADIUS := 3.5
const OUTDOOR_FULL_SOUND_HEIGHT := 2.5


var speaker: AudioStreamPlayer3D
var low_pass: AudioEffectLowPassFilter
var transition: Tween
var target_acoustic_mix := 0.0
var acoustic_mix := 0.0

var subway_station: Node3D
var subway_transition: Tween
var subway_isolation := 0.0
var subway_target := false
var subway_muted_bus := false


var outdoor_lounge: Node3D
var outdoor_area_size := Vector2.ZERO



func _ready() -> void:
    if not ResourceLoader.exists(MUSIC_PATH):
        push_warning("[NightclubMusic] Audio unavailable")
        return

    var stream := load(MUSIC_PATH) as AudioStreamMP3

    if stream == null:
        push_warning("[NightclubMusic] Invalid audio stream")
        return

    configure_audio_bus()
    create_speaker(stream)

    configure_outdoor_zone()

    var timer := Timer.new()
    timer.wait_time = 0.2
    timer.timeout.connect(update_acoustics)
    add_child(timer)

    update_acoustics()
    timer.start()

    print("[NightclubMusic] Spatial music initialized")


func configure_audio_bus() -> void:
    var index := AudioServer.get_bus_index(MUSIC_BUS)

    if index == -1:
        AudioServer.add_bus()
        index = AudioServer.bus_count - 1
        AudioServer.set_bus_name(index, MUSIC_BUS)
        AudioServer.set_bus_send(index, &"Master")

    for i in range(AudioServer.get_bus_effect_count(index)):
        var effect := AudioServer.get_bus_effect(index, i)

        if effect is AudioEffectLowPassFilter:
            low_pass = effect
            break

    if low_pass == null:
        low_pass = AudioEffectLowPassFilter.new()
        AudioServer.add_bus_effect(index, low_pass)

    low_pass.cutoff_hz = OUTSIDE_CUTOFF


func create_speaker(stream: AudioStreamMP3) -> void:
    speaker = AudioStreamPlayer3D.new()
    speaker.name = "NightclubSpeaker"

    var track := stream.duplicate() as AudioStreamMP3
    track.loop = true
    speaker.stream = track

    speaker.bus = MUSIC_BUS
    speaker.volume_db = OUTSIDE_VOLUME
    speaker.unit_size = 12.0
    speaker.max_distance = HEARING_DISTANCE
    speaker.max_polyphony = 1

    speaker.attenuation_model = \
        AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE

    speaker.attenuation_filter_db = 0.0
    speaker.doppler_tracking = \
        AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED

    add_child(speaker)

    var dj := get_parent().find_child(
        "DJSpawn", true, false
    ) as Node3D

    if dj != null:
        speaker.global_position = \
            dj.global_position + Vector3(0, 1.5, 0)
    else:
        speaker.global_position = \
            CLUB_CENTER + Vector3(0, 1.8, 0)

    speaker.play()

    print("[NightclubMusic] Speaker: ", speaker.global_position)


func update_acoustics() -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    _update_subway_isolation(
        camera.global_position
    )

    var offset := camera.global_position - CLUB_CENTER

    var edge_distance := minf(
        CLUB_WIDTH * 0.5 - 0.15 - absf(offset.x),
        CLUB_DEPTH * 0.5 - 0.15 - absf(offset.z)
    )

    edge_distance = minf(
        edge_distance,
        minf(offset.y, CLUB_HEIGHT - offset.y)
    )

    var interior_mix := smoothstep(
        -ACOUSTIC_BLEND_OUTSIDE,
        ACOUSTIC_BLEND_INSIDE,
        edge_distance
    )

    var outdoor_mix := get_outdoor_acoustic_mix(
        camera.global_position
    )

    var extra_mix := get_extra_acoustic_mix(
        camera.global_position
    )

    var target := maxf(
        interior_mix,
        maxf(outdoor_mix, extra_mix)
    )

    if is_equal_approx(target, target_acoustic_mix):
        return

    if target > 0.0 and target < 1.0:
        if absf(target - target_acoustic_mix) < 0.015:
            return

    target_acoustic_mix = target

    if transition != null and transition.is_valid():
        transition.kill()

    var duration := ACOUSTIC_EXIT_TIME

    if target > acoustic_mix:
        duration = ACOUSTIC_ENTER_TIME

    transition = create_tween()

    transition.tween_method(
        apply_acoustics,
        acoustic_mix,
        target,
        duration
    ).set_trans(
        Tween.TRANS_SINE
    ).set_ease(
        Tween.EASE_OUT
    )


func apply_acoustics(value: float) -> void:
    acoustic_mix = value

    low_pass.cutoff_hz = OUTSIDE_CUTOFF * pow(
        INSIDE_CUTOFF / OUTSIDE_CUTOFF,
        value
    )

    _apply_music_volume()


func configure_outdoor_zone() -> void:
    var city := get_parent().get_parent()

    outdoor_lounge = city.get_node_or_null(
        "NightclubOutdoorLounge"
    ) as Node3D

    if outdoor_lounge == null:
        push_warning("[NightclubMusic] Outdoor lounge unavailable")
        return

    var dimensions: Variant = outdoor_lounge.get("area_size")

    if dimensions is Vector2:
        outdoor_area_size = dimensions

    print(
        "[NightclubMusic] Outdoor sound area: ",
        outdoor_area_size
    )


func get_outdoor_acoustic_mix(
    world_position: Vector3
) -> float:

    var edge_distance: float

    if (
        is_instance_valid(outdoor_lounge)
        and outdoor_area_size.x > 0.0
        and outdoor_area_size.y > 0.0
    ):
        var local_position := outdoor_lounge.to_local(
            world_position
        )

        edge_distance = minf(
            outdoor_area_size.x * 0.5
            - absf(local_position.x),

            outdoor_area_size.y * 0.5
            - absf(local_position.z)
        )

        edge_distance = minf(
            edge_distance,
            minf(
                local_position.y + 0.2,
                3.0 - local_position.y
            )
        )

    else:
        var offset := (
            world_position - OUTDOOR_FULL_SOUND_CENTER
        )

        edge_distance = minf(
            OUTDOOR_FULL_SOUND_RADIUS
            - Vector2(offset.x, offset.z).length(),

            OUTDOOR_FULL_SOUND_HEIGHT
            - absf(offset.y)
        )

    return smoothstep(
        -ACOUSTIC_BLEND_OUTSIDE,
        ACOUSTIC_BLEND_INSIDE,
        edge_distance
    )

func get_extra_acoustic_mix(
    world_position: Vector3
) -> float:

    var offset := (
        world_position - EXTRA_MUSIC_ZONE_CENTER
    )

    var edge_distance := (
        EXTRA_MUSIC_ZONE_RADIUS
        - Vector2(offset.x, offset.z).length()
    )

    edge_distance = minf(
        edge_distance,
        minf(
            offset.y + 0.2,
            3.0 - offset.y
        )
    )

    return smoothstep(
        -ACOUSTIC_BLEND_OUTSIDE,
        ACOUSTIC_BLEND_INSIDE,
        edge_distance
    )



func _update_subway_isolation(
    world_position: Vector3
) -> void:
    if not is_instance_valid(subway_station):
        subway_station = (
            get_tree().get_first_node_in_group(
                "subway_acoustic_zone"
            ) as Node3D
        )

    var underground := false

    if is_instance_valid(subway_station):
        underground = bool(
            subway_station.call(
                "contains_player_position",
                world_position
            )
        )

        var location := subway_station.to_local(
            world_position
        )

        var underground_stairs := (
            location.y <= -0.2
            and location.y >= -4.8
            and absf(location.x) <= 2.4
            and location.z >= -6.3
            and location.z <= 2.3
        )

        underground = underground or underground_stairs

    if underground == subway_target:
        return

    subway_target = underground

    if subway_transition != null:
        if subway_transition.is_valid():
            subway_transition.kill()

    if not underground:
        _restore_nightclub_bus()

    var target := 1.0 if underground else 0.0

    var duration := 0.45 if underground else 0.75

    subway_transition = create_tween()

    subway_transition.tween_method(
        _apply_subway_isolation,
        subway_isolation,
        target,
        duration
    ).set_trans(
        Tween.TRANS_SINE
    ).set_ease(
        Tween.EASE_IN_OUT
    )

    print(
        "[NightclubMusic] Subway isolation: ",
        "enabled" if underground else "disabled"
    )


func _apply_subway_isolation(value: float) -> void:
    subway_isolation = clampf(value, 0.0, 1.0)

    _apply_music_volume()

    if subway_target and subway_isolation >= 0.999:
        var index := AudioServer.get_bus_index(
            MUSIC_BUS
        )

        if index >= 0:
            if not AudioServer.is_bus_mute(index):
                AudioServer.set_bus_mute(index, true)
                subway_muted_bus = true


func _apply_music_volume() -> void:
    if not is_instance_valid(speaker):
        return

    var normal_volume := lerpf(
        OUTSIDE_VOLUME,
        INSIDE_VOLUME,
        acoustic_mix
    )

    speaker.volume_db = lerpf(
        normal_volume,
        -80.0,
        subway_isolation
    )


func _restore_nightclub_bus() -> void:
    if not subway_muted_bus:
        return

    var index := AudioServer.get_bus_index(MUSIC_BUS)

    if index >= 0:
        AudioServer.set_bus_mute(index, false)

    subway_muted_bus = false


func _exit_tree() -> void:
    _restore_nightclub_bus()
