extends AudioStreamPlayer3D

@export var minimum_interval: float = 20.0
@export var maximum_interval: float = 90.0

var samples: Array[AudioStream] = []
var bark_timer: Timer

var previous_sample: int = -1


func _ready() -> void:
    volume_db = -3.0
    unit_size = 10.0
    max_distance = 60.0

    for index in range(1, 8):
        var path := "res://assets/audio/animals/dog/bark_%02d.wav" % index

        var wav := load(path) as AudioStreamWAV

        if wav != null:
            wav = wav.duplicate() as AudioStreamWAV
            wav.loop_mode = AudioStreamWAV.LOOP_DISABLED

            samples.append(wav)

    if samples.is_empty():
        push_warning("[DogBark] No audio samples")
        return

    bark_timer = Timer.new()
    bark_timer.one_shot = true
    bark_timer.timeout.connect(try_bark)

    add_child(bark_timer)

    finished.connect(schedule_next_bark)

    bark_timer.start(randf_range(5.0, 12.0))

    print("[DogBark] Loaded variations: ", samples.size())


func try_bark() -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        bark_timer.start(5.0)
        return

    var distance_squared := global_position.distance_squared_to(
        camera.global_position
    )

    if distance_squared > max_distance * max_distance:
        bark_timer.start(5.0)
        return

    var index := randi_range(0, samples.size() - 1)

    if index == previous_sample and samples.size() > 1:
        index = (index + 1) % samples.size()

    previous_sample = index

    stream = samples[index]

    pitch_scale = randf_range(0.95, 1.05)
    volume_db = randf_range(-4.0, -2.0)

    play()


func schedule_next_bark() -> void:
    bark_timer.start(
        randf_range(minimum_interval, maximum_interval)
    )
