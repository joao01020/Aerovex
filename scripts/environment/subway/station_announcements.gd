extends Node3D

const Layout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)

const ANNOUNCEMENTS := [
    "res://assets/audio/ambience/station/station_safety_announcement.wav",
    "res://assets/audio/ambience/station/station_delay_announcement.wav"
]

const INTERVALS := [60, 120, 300, 600]

const CHECK_INTERVAL := 1.0
const FIRST_ANNOUNCEMENT_DELAY := 5.0

const ENTER_MARGIN := 5.0
const EXIT_MARGIN := 8.0

const SPEAKER_POSITIONS := [
    Vector3(0.0, 0.8, -2.0),
    Vector3(0.0, -1.5, 7.0),
    Vector3(0.0, -3.5, 15.0),
    Vector3(0.0, -6.4, 20.0),
    Vector3(0.0, -6.5, 29.0),
    Vector3(0.0, -6.5, 42.0),
    Vector3(0.0, -6.5, 55.0)
]

var _station: Node3D
var _player: Node3D
var _emitter: AudioStreamPlayer3D

var _active := false
var _remaining := 0.0
var _next_index := 0

var _pending_path := ""
var _cache: Dictionary = {}

var _rng := RandomNumberGenerator.new()

const AMBIENT_PATH := (
    "res://assets/audio/ambience/station/"
    + "station_ambient_loop.wav"
)

const AMBIENT_VOLUME_DB := -8.0

var _ambient: AudioStreamPlayer3D

var _ambient_loading := false
var _ambient_failed := false

var _ambient_fade: Tween
var _ambient_move: Tween

var _ambient_target_db := -80.0
var _ambient_target_position := Vector3.ZERO


var _position_transition: Tween
var _volume_transition: Tween

var _speaker_target := Vector3.ZERO
var _volume_target := -5.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE

    _station = get_parent() as Node3D

    _rng.randomize()

    var timer := Timer.new()

    timer.name = "StationAudioTimer"
    timer.wait_time = CHECK_INTERVAL
    timer.ignore_time_scale = true

    add_child(timer)

    timer.timeout.connect(_tick)
    timer.start()

    print("[StationAudio] Optimized system initialized")


func _resolve_player() -> void:
    if is_instance_valid(_player):
        return

    _player = _station.get_node_or_null(
        "../Player"
    ) as Node3D

    if is_instance_valid(_player):
        return

    var scene := get_tree().current_scene

    if scene != null:
        _player = scene.find_child(
            "Player",
            true,
            false
        ) as Node3D


func _station_gain() -> float:
    if not is_instance_valid(_player):
        return 0.0

    var world_position := _player.global_position

    if bool(_station.call(
        "contains_player_position",
        world_position
    )):
        return 1.0

    var location := _station.to_local(
        world_position
    )

    var inside_stairs := (
        absf(location.x) <= 2.5
        and location.z >= -6.5
        and location.z <= 2.5
        and location.y >= -4.8
        and location.y <= 0.2
    )

    if not inside_stairs:
        return 0.0

    return smoothstep(
        0.2,
        3.4,
        -location.y
    )


func _tick() -> void:
    _resolve_player()

    var gain := _station_gain()
    var nearby := gain > 0.001

    if nearby and not _active:
        _active = true
        _remaining = FIRST_ANNOUNCEMENT_DELAY

        print("[StationAudio] Player entered audio region")

    elif not nearby and _active:
        _deactivate()

    # Finish any pending asynchronous load.
    _check_pending_load()
    _update_ambient(gain)

    if not _active:
        return

    if is_instance_valid(_emitter):
        if _emitter.playing:
            _update_live_speaker(gain)
            return

    if not _pending_path.is_empty():
        return

    if gain < 0.15:
        return

    _remaining -= CHECK_INTERVAL

    if _remaining > 0.0:
        return

    var audio_path: String = ANNOUNCEMENTS[_next_index]

    if _cache.has(audio_path):
        var stream := _cache[audio_path] as AudioStreamWAV

        if stream != null:
            _play_announcement(stream)

        return

    var result := ResourceLoader.load_threaded_request(
        audio_path,
        "AudioStreamWAV"
    )

    if result != OK:
        _remaining = 60.0
        return

    _pending_path = audio_path


func _check_pending_load() -> void:
    if _pending_path.is_empty():
        return

    var status := ResourceLoader.load_threaded_get_status(
        _pending_path
    )

    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        return

    if status == ResourceLoader.THREAD_LOAD_LOADED:
        var stream := ResourceLoader.load_threaded_get(
            _pending_path
        ) as AudioStreamWAV

        if stream != null and _active:
            stream.loop_mode = AudioStreamWAV.LOOP_DISABLED

            _cache[_pending_path] = stream

        elif _active:
            _remaining = 60.0

    elif _active:
        _remaining = 60.0

    _pending_path = ""


func _nearest_speaker() -> Vector3:
    var location := _station.to_local(
        _player.global_position
    )

    var nearest: Vector3 = SPEAKER_POSITIONS[0]
    var best_distance := INF

    for point in SPEAKER_POSITIONS:
        var distance: float = location.distance_squared_to(point)

        if distance < best_distance:
            best_distance = distance
            nearest = point

    return _station.to_global(nearest)


func _play_announcement(stream: AudioStreamWAV) -> void:
    if not is_instance_valid(_emitter):
        _emitter = AudioStreamPlayer3D.new()

        _emitter.name = "StationSpeaker"
        _emitter.volume_db = -5.0
        _emitter.unit_size = 4.0
        # Volume controlled exclusively by acoustic zones.
        _emitter.max_distance = 0.0

        _emitter.attenuation_model = (
            AudioStreamPlayer3D.ATTENUATION_DISABLED
        )

        _emitter.attenuation_filter_db = 0.0

        # Preserve spatial direction.
        _emitter.panning_strength = 1.0
        _emitter.max_polyphony = 1

        _emitter.doppler_tracking = (
            AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
        )

        add_child(_emitter)

        _emitter.finished.connect(
            _on_announcement_finished
        )

    if _position_transition != null:
        if _position_transition.is_valid():
            _position_transition.kill()

    if _volume_transition != null:
        if _volume_transition.is_valid():
            _volume_transition.kill()

    _speaker_target = _nearest_speaker()

    _emitter.global_position = _speaker_target

    _volume_target = _gain_to_volume(
        _station_gain()
    )

    _emitter.volume_db = _volume_target
    _emitter.stream = stream

    _emitter.play()

    print(
        "[StationAudio] Announcement ",
        _next_index + 1,
        " playing"
    )

    _next_index = (
        (_next_index + 1) % ANNOUNCEMENTS.size()
    )


func _on_announcement_finished() -> void:
    if not _active:
        return

    var index := _rng.randi_range(
        0,
        INTERVALS.size() - 1
    )

    _remaining = float(INTERVALS[index])

    print(
        "[StationAudio] Next announcement in ",
        _remaining,
        " seconds"
    )


func _deactivate() -> void:
    _active = false
    _remaining = 0.0

    if _position_transition != null:
        if _position_transition.is_valid():
            _position_transition.kill()

    if _volume_transition != null:
        if _volume_transition.is_valid():
            _volume_transition.kill()

    if is_instance_valid(_emitter):
        _volume_target = -80.0

        _volume_transition = create_tween()

        _volume_transition.tween_property(
            _emitter,
            "volume_db",
            -80.0,
            0.45
        )

        _volume_transition.finished.connect(
            _release_emitter
        )

    _cache.clear()

    print("[StationAudio] Player left station region")
    print("[StationAudio] Audio emitter released")



func _gain_to_volume(gain: float) -> float:
    return maxf(
        -80.0,
        -5.0 + linear_to_db(
            maxf(0.0001, gain)
        )
    )


func _update_live_speaker(gain: float) -> void:
    if not is_instance_valid(_emitter):
        return

    var target := _nearest_speaker()

    if target.distance_squared_to(_speaker_target) > 0.01:
        _speaker_target = target

        if _position_transition != null:
            if _position_transition.is_valid():
                _position_transition.kill()

        _position_transition = create_tween()

        _position_transition.tween_property(
            _emitter,
            "global_position",
            target,
            0.6
        ).set_trans(
            Tween.TRANS_SINE
        )

    var target_volume := _gain_to_volume(gain)

    if absf(target_volume - _volume_target) > 0.1:
        _volume_target = target_volume

        if _volume_transition != null:
            if _volume_transition.is_valid():
                _volume_transition.kill()

        _volume_transition = create_tween()

        _volume_transition.tween_property(
            _emitter,
            "volume_db",
            target_volume,
            0.65
        ).set_trans(
            Tween.TRANS_SINE
        )


func _release_emitter() -> void:
    if _active:
        return

    if not is_instance_valid(_emitter):
        return

    _emitter.stop()
    _emitter.stream = null
    _emitter.queue_free()

    _emitter = null

    print("[StationAudio] Exit fade completed")



func _update_ambient(gain: float) -> void:
    if _ambient_loading:
        var status := ResourceLoader.load_threaded_get_status(
            AMBIENT_PATH
        )

        if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            return

        _ambient_loading = false

        if status == ResourceLoader.THREAD_LOAD_LOADED:
            var stream := ResourceLoader.load_threaded_get(
                AMBIENT_PATH
            ) as AudioStreamWAV

            if stream == null:
                _ambient_failed = true

            elif _active and gain > 0.001:
                _start_ambient(stream, gain)

        else:
            _ambient_failed = true

    if not _active or gain <= 0.001:
        _fade_out_ambient()
        return

    if is_instance_valid(_ambient):
        _update_ambient_volume(gain)
        _update_ambient_position()
        return

    if _ambient_failed or gain < 0.15:
        return

    var result := ResourceLoader.load_threaded_request(
        AMBIENT_PATH,
        "AudioStreamWAV"
    )

    if result == OK:
        _ambient_loading = true
    else:
        _ambient_failed = true


func _start_ambient(
    original: AudioStreamWAV,
    gain: float
) -> void:
    if is_instance_valid(_ambient):
        return

    var stream := original.duplicate() as AudioStreamWAV

    if stream == null or stream.get_length() <= 0.0:
        _ambient_failed = true
        return

    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin = 0

    stream.loop_end = roundi(
        stream.get_length() * stream.mix_rate
    )

    _ambient = AudioStreamPlayer3D.new()

    _ambient.name = "StationAmbient"
    _ambient.stream = stream

    _ambient.max_polyphony = 1
    _ambient.volume_db = -80.0
    _ambient.max_distance = 0.0

    _ambient.attenuation_model = (
        AudioStreamPlayer3D.ATTENUATION_DISABLED
    )

    _ambient.attenuation_filter_db = 0.0
    _ambient.panning_strength = 0.25

    _ambient.doppler_tracking = (
        AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    )

    add_child(_ambient)

    _ambient_target_position = _nearest_speaker()

    _ambient.global_position = _ambient_target_position

    _ambient_target_db = -80.0

    _ambient.play()

    _update_ambient_volume(gain)

    print("[StationAmbient] Loop activated")


func _update_ambient_volume(gain: float) -> void:
    if not is_instance_valid(_ambient):
        return

    var target := maxf(
        -80.0,
        AMBIENT_VOLUME_DB + linear_to_db(
            maxf(0.0001, gain)
        )
    )

    if absf(target - _ambient_target_db) <= 0.1:
        return

    _ambient_target_db = target

    if _ambient_fade != null:
        if _ambient_fade.is_valid():
            _ambient_fade.kill()

    _ambient_fade = create_tween()

    _ambient_fade.tween_property(
        _ambient,
        "volume_db",
        target,
        0.8
    ).set_trans(
        Tween.TRANS_SINE
    )


func _update_ambient_position() -> void:
    if not is_instance_valid(_ambient):
        return

    var target := _nearest_speaker()

    if target.distance_squared_to(
        _ambient_target_position
    ) <= 0.01:
        return

    _ambient_target_position = target

    if _ambient_move != null:
        if _ambient_move.is_valid():
            _ambient_move.kill()

    _ambient_move = create_tween()

    _ambient_move.tween_property(
        _ambient,
        "global_position",
        target,
        0.8
    ).set_trans(
        Tween.TRANS_SINE
    )


func _fade_out_ambient() -> void:
    if not is_instance_valid(_ambient):
        return

    if _ambient_target_db == -80.0:
        return

    _ambient_target_db = -80.0

    if _ambient_move != null:
        if _ambient_move.is_valid():
            _ambient_move.kill()

    if _ambient_fade != null:
        if _ambient_fade.is_valid():
            _ambient_fade.kill()

    _ambient_fade = create_tween()

    _ambient_fade.tween_property(
        _ambient,
        "volume_db",
        -80.0,
        0.6
    )

    _ambient_fade.finished.connect(
        _release_ambient
    )


func _release_ambient() -> void:
    if _active:
        return

    if not is_instance_valid(_ambient):
        return

    _ambient.stop()
    _ambient.stream = null
    _ambient.queue_free()

    _ambient = null

    print("[StationAmbient] Loop stopped and released")
