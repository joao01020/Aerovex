extends AudioStreamPlayer3D

@export var start_hour: float = 23.0
@export var shower_duration: float = 45.0

@export var activation_distance: float = 9.0
@export var deactivation_distance: float = 11.0

var atmosphere: Node
var sleep_service: Node

var distance_timer: Timer
var shower_timer: Timer

var shower_started: bool = false
var shower_completed: bool = false

var last_night: int = -1
var lookup_attempts: int = 0


func _ready() -> void:
    var wav := load(
        "res://assets/audio/ambience/residential/house_shower.wav"
    ) as AudioStreamWAV

    if wav == null:
        push_warning("[HouseShower] Audio unavailable")
        return

    wav = wav.duplicate() as AudioStreamWAV

    wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
    wav.loop_begin = 0
    wav.loop_end = roundi(wav.get_length() * wav.mix_rate)

    stream = wav

    volume_db = -7.0
    unit_size = 2.5
    max_distance = 8.0

    shower_timer = Timer.new()
    shower_timer.one_shot = true
    shower_timer.timeout.connect(finish_shower)

    add_child(shower_timer)

    distance_timer = Timer.new()
    distance_timer.wait_time = 0.75
    distance_timer.timeout.connect(update_shower)

    add_child(distance_timer)
    distance_timer.start()


func find_services() -> void:
    for node in get_tree().root.find_children("*", "", true, false):
        var script := node.get_script() as Script

        if script == null:
            continue

        if script.resource_path == "res://scripts/environment/atmosphere.gd":
            atmosphere = node

        elif script.resource_path == "res://scripts/world/sleep_service.gd":
            sleep_service = node


func update_shower() -> void:
    if not is_instance_valid(atmosphere):
        find_services()

        if atmosphere == null:
            lookup_attempts += 1

            if lookup_attempts >= 8:
                distance_timer.stop()
                push_warning("[HouseShower] Atmosphere unavailable")

            return

    if is_instance_valid(sleep_service):
        if sleep_service.has_method("get_current_night"):
            var current_night := int(
                sleep_service.call("get_current_night")
            )

            if current_night != last_night:
                reset_shower()
                last_night = current_night

    var hour := float(atmosphere.get("current_hour"))

    if hour >= 6.0 and hour < start_hour:
        if shower_started:
            reset_shower()

        return

    if shower_completed:
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        if playing:
            stop()
        return

    var distance_squared := global_position.distance_squared_to(
        camera.global_position
    )

    if playing:
        if distance_squared > deactivation_distance * deactivation_distance:
            stop()

        return

    if distance_squared > activation_distance * activation_distance:
        return

    if not shower_started:
        if hour < start_hour:
            return

        shower_started = true
        shower_timer.start(shower_duration)

        play()

        print("[HouseShower] Started")
        return

    if shower_timer.time_left > 0.0:
        var elapsed := shower_duration - shower_timer.time_left

        play(fposmod(elapsed, stream.get_length()))


func finish_shower() -> void:
    stop()
    shower_completed = true

    print("[HouseShower] Finished")


func reset_shower() -> void:
    stop()
    shower_timer.stop()

    shower_started = false
    shower_completed = false
