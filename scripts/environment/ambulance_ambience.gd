extends AudioStreamPlayer3D

@export var start_hour: float = 23.0
@export var end_hour: float = 6.0

@export var interval_options: Array[float] = [
    120.0,
    300.0,
    600.0,
    1200.0
]

var previous_interval_index: int = -1

@export var minimum_distance: float = 60.0
@export var maximum_distance: float = 85.0

@export var route_half_length: float = 50.0

var atmosphere: Node
var event_timer: Timer
var movement_tween: Tween

var night_active: bool = false
var remaining_time: float = 0.0
var lookup_attempts: int = 0


func _ready() -> void:
    var wav := load(
        "res://assets/audio/ambience/urban/ambulance_passby_v2.wav"
    ) as AudioStreamWAV

    if wav == null:
        push_warning("[Ambulance] Audio unavailable")
        return

    wav = wav.duplicate() as AudioStreamWAV
    wav.loop_mode = AudioStreamWAV.LOOP_DISABLED

    stream = wav

    volume_db = -7.0
    unit_size = 35.0
    max_distance = 150.0

    finished.connect(finish_event)

    event_timer = Timer.new()
    event_timer.wait_time = 1.0
    event_timer.timeout.connect(update_ambience)

    add_child(event_timer)
    event_timer.start()

    print("[Ambulance] Ambient system initialized")


func find_atmosphere() -> Node:
    for node in get_tree().root.find_children("*", "", true, false):
        var script := node.get_script() as Script

        if script != null:
            if script.resource_path == "res://scripts/environment/atmosphere.gd":
                return node

    return null


func update_ambience() -> void:
    if not is_instance_valid(atmosphere):
        atmosphere = find_atmosphere()

        if atmosphere == null:
            lookup_attempts += 1

            if lookup_attempts >= 8:
                event_timer.stop()
                push_warning("[Ambulance] Atmosphere unavailable")

            return

    var hour := float(atmosphere.get("current_hour"))

    var is_night := hour >= start_hour or hour < end_hour

    if not is_night:
        night_active = false

        if playing:
            cancel_event()

        return

    if not night_active:
        night_active = true
        remaining_time = randf_range(10.0, 30.0)

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    if playing:
        var distance_squared := global_position.distance_squared_to(
            camera.global_position
        )

        # Prevent the invisible vehicle from getting too close.
        if distance_squared < 40.0 * 40.0:
            cancel_event()

        return

    remaining_time -= event_timer.wait_time

    if remaining_time <= 0.0:
        start_event(camera.global_position)


func start_event(listener_position: Vector3) -> void:
    var angle := randf_range(0.0, TAU)

    var direction := Vector3(
        cos(angle), 0.0, sin(angle)
    )

    var tangent := Vector3(
        -direction.z, 0.0, direction.x
    )

    var distance := randf_range(
        minimum_distance, maximum_distance
    )

    var route_center := listener_position + direction * distance

    route_center.y = listener_position.y

    var start_position := route_center + tangent * route_half_length
    var end_position := route_center - tangent * route_half_length

    if randf() < 0.5:
        var temporary := start_position
        start_position = end_position
        end_position = temporary

    global_position = start_position

    volume_db = randf_range(-9.0, -5.0)
    pitch_scale = 1.0

    play()

    movement_tween = create_tween()

    movement_tween.tween_property(
        self,
        "global_position",
        end_position,
        stream.get_length()
    ).set_trans(Tween.TRANS_LINEAR)

    print("[Ambulance] Distant pass started")


func finish_event() -> void:
    if movement_tween != null:
        movement_tween.kill()
        movement_tween = null

    remaining_time = choose_interval()

    print("[Ambulance] Next interval: ",
        remaining_time / 60.0, " minutes")


func cancel_event() -> void:
    stop()
    finish_event()


func choose_interval() -> float:
    if interval_options.is_empty():
        return 300.0

    var index := randi_range(0, interval_options.size() - 1)

    if index == previous_interval_index and interval_options.size() > 1:
        index = (
            index + randi_range(1, interval_options.size() - 1)
        ) % interval_options.size()

    previous_interval_index = index

    return interval_options[index]
