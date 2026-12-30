extends Node3D

const PATHS := [
    "res://assets/audio/ambience/construction/construction_tarp_wind.wav",
    "res://assets/audio/ambience/construction/construction_cable_wind.wav"
]

const RANGES := [24.0, 38.0]
const UNIT_SIZES := [5.0, 12.0]


const VOLUMES := [-8.0, -5.0]

const NIGHT_START := 23.0
const NIGHT_END := 0.0

var player: Node3D
var atmosphere: Node

var anchors: Array[Marker3D] = []
var streams: Array[AudioStreamWAV] = [null, null]
var pending: Array[bool] = [false, false]
var failed: Array[bool] = [false, false]

var completed: Array[bool] = [false, false]

var speaker: AudioStreamPlayer3D
var active_source: int = -1


func _ready() -> void:
    var positions: Array[Vector3] = get_parent().call(
        "get_night_audio_positions"
    )

    for i in range(positions.size()):
        var marker := Marker3D.new()

        marker.name = (
            "TarpAudioAnchor" if i == 0
            else "CableAudioAnchor"
        )

        marker.position = positions[i]
        add_child(marker)
        anchors.append(marker)


    var timer := Timer.new()
    timer.name = "ConstructionAudioTimer"
    timer.wait_time = 1.0
    timer.ignore_time_scale = true
    timer.process_mode = Node.PROCESS_MODE_PAUSABLE

    timer.timeout.connect(_tick)
    add_child(timer)
    timer.start()

    print("[ConstructionAudio] Night ambience initialized")


func _resolve_world() -> void:
    var world: Node = self

    while world != null:
        var candidate := world.get_node_or_null(
            "Player"
        ) as Node3D

        var clock := world.get_node_or_null(
            "Atmosphere"
        )

        if candidate != null and clock != null:
            player = candidate
            atmosphere = clock
            return

        world = world.get_parent()


func _tick() -> void:
    if not is_instance_valid(player) or not is_instance_valid(atmosphere):
        _resolve_world()

    var nearby: Array[bool] = [false, false]

    if is_instance_valid(player) and is_instance_valid(atmosphere):
        var hour := fposmod(
            float(atmosphere.get("current_hour")),
            24.0
        )

        var night := (
            hour >= NIGHT_START or hour < NIGHT_END
        )

        for i in range(2):
            if completed[i]:
                continue

            var distance := player.global_position.distance_squared_to(
                anchors[i].global_position
            )

            var finishing := (
                active_source == i
                and is_instance_valid(speaker)
                and speaker.playing
            )

            nearby[i] = (
                (night or finishing)
                and distance <= RANGES[i] * RANGES[i]
            )

    for i in range(2):
        _update_resource(i, nearby[i])

    if is_instance_valid(speaker):
        if active_source >= 0 and not nearby[active_source]:
            speaker.stop()
            speaker.stream = null
            active_source = -1

        elif not speaker.playing:
            speaker.stream = null
            active_source = -1

    if not nearby[0] and not nearby[1]:
        _release_speaker()

        if completed[0] and completed[1]:
            var timer := get_node_or_null(
                "ConstructionAudioTimer"
            ) as Timer

            if timer != null:
                timer.stop()

            print("[ConstructionAudio] All events completed")

        return

    if is_instance_valid(speaker) and speaker.playing:
        return

    for i in range(2):
        if nearby[i] and streams[i] != null:
            _play_event(i)
            break


func _on_event_finished() -> void:
    if active_source >= 0:
        completed[active_source] = true

        print(
            "[ConstructionAudio] Event completed: ",
            active_source
        )

        active_source = -1


func _update_resource(index: int, needed: bool) -> void:
    var path: String = PATHS[index]

    if pending[index]:
        var status := ResourceLoader.load_threaded_get_status(path)

        if status == ResourceLoader.THREAD_LOAD_LOADED:
            var loaded := ResourceLoader.load_threaded_get(path) as AudioStreamWAV

            pending[index] = false

            if loaded == null:
                failed[index] = true

            elif needed:
                streams[index] = loaded.duplicate() as AudioStreamWAV
                streams[index].loop_mode = AudioStreamWAV.LOOP_DISABLED

        elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
            pending[index] = false
            failed[index] = true
            push_warning("[ConstructionAudio] Load failed: " + path)

    if not needed:
        streams[index] = null
        return

    if streams[index] != null or pending[index] or failed[index]:
        return

    var error := ResourceLoader.load_threaded_request(
        path,
        "AudioStreamWAV"
    )

    if error == OK:
        pending[index] = true
    else:
        failed[index] = true
        push_warning("[ConstructionAudio] Request failed: " + path)


func _play_event(index: int) -> void:
    if not is_instance_valid(speaker):
        speaker = AudioStreamPlayer3D.new()
        speaker.name = "ConstructionWindSpeaker"

        speaker.max_polyphony = 1

        speaker.finished.connect(
            _on_event_finished
        )

        speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE

        speaker.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED

        add_child(speaker)

    speaker.global_position = anchors[index].global_position

    speaker.unit_size = UNIT_SIZES[index]
    speaker.max_distance = RANGES[index]

    speaker.volume_db = VOLUMES[index] + randf_range(-2.0, 1.0)
    speaker.pitch_scale = randf_range(0.95, 1.05)

    speaker.stream = streams[index]

    active_source = index

    speaker.play()


func _release_speaker() -> void:
    if is_instance_valid(speaker):
        speaker.stop()
        speaker.stream = null
        speaker.queue_free()
        speaker = null

    active_source = -1
