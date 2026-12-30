extends Node3D

const AUDIO_PATH := (
    "res://assets/audio/ambience/industrial/"
    + "industrial_pump_loop.wav"
)

const PUMP_POSITIONS := [
    Vector3(67.589, 1.375, -76.331),
    Vector3(74.926, 1.400, -76.537)
]

const AUDIBLE_DISTANCE := 22.0
const START_DISTANCE := 27.0
const STOP_DISTANCE := 32.0
const CHECK_INTERVAL := 0.75

var _player: Node3D
var _stream: AudioStreamWAV

var _emitters: Array[AudioStreamPlayer3D] = []

var _audio_unavailable := false


func _ready() -> void:
    _emitters.resize(PUMP_POSITIONS.size())

    var timer := Timer.new()

    timer.name = "ProximityTimer"
    timer.wait_time = CHECK_INTERVAL
    timer.one_shot = false

    add_child(timer)

    timer.timeout.connect(_update_proximity)
    timer.start()

    _update_proximity()

    print("[IndustrialAudio] Proximity system ready")


func _update_proximity() -> void:
    if not is_instance_valid(_player):
        var scene := get_tree().current_scene

        if scene != null:
            _player = scene.find_child(
                "Player",
                true,
                false
            ) as Node3D

    if not is_instance_valid(_player):
        for i in range(PUMP_POSITIONS.size()):
            _stop_pump(i)

        return

    var player_position := _player.global_position

    for i in range(PUMP_POSITIONS.size()):
        var distance_squared: float = (
            player_position.distance_squared_to(
                PUMP_POSITIONS[i]
            )
        )

        if is_instance_valid(_emitters[i]):
            if distance_squared >= STOP_DISTANCE * STOP_DISTANCE:
                _stop_pump(i)

        elif distance_squared <= START_DISTANCE * START_DISTANCE:
            _start_pump(i)


func _load_audio() -> bool:
    if _stream != null:
        return true

    if _audio_unavailable:
        return false

    if not ResourceLoader.exists(AUDIO_PATH):
        _audio_unavailable = true
        push_warning("[IndustrialAudio] Audio not found")
        return false

    var original := load(AUDIO_PATH) as AudioStreamWAV

    if original == null:
        _audio_unavailable = true
        return false

    if original.get_length() <= 0.0:
        _audio_unavailable = true
        return false

    _stream = original.duplicate() as AudioStreamWAV

    _stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    _stream.loop_begin = 0

    _stream.loop_end = roundi(
        _stream.get_length() * _stream.mix_rate
    )

    return true


func _start_pump(index: int) -> void:
    if is_instance_valid(_emitters[index]):
        return

    if not _load_audio():
        return

    var emitter := AudioStreamPlayer3D.new()

    emitter.name = "Pump%02d" % (index + 1)
    emitter.stream = _stream

    emitter.volume_db = -8.0
    emitter.unit_size = 3.0
    emitter.max_distance = AUDIBLE_DISTANCE
    emitter.max_polyphony = 1

    emitter.pitch_scale = (
        0.98 if index == 0 else 1.02
    )

    add_child(emitter)

    emitter.global_position = PUMP_POSITIONS[index]

    _emitters[index] = emitter

    emitter.play(
        0.0 if index == 0 else 3.7
    )

    print(
        "[IndustrialAudio] Pump ",
        index + 1,
        " activated"
    )


func _stop_pump(index: int) -> void:
    var emitter := _emitters[index]

    if not is_instance_valid(emitter):
        return

    emitter.stop()
    emitter.stream = null
    emitter.queue_free()

    _emitters[index] = null

    print(
        "[IndustrialAudio] Pump ",
        index + 1,
        " deactivated"
    )
