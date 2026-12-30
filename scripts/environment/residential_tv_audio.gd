extends AudioStreamPlayer3D

const EVENT_FILE = "user://house_01_tv_dinner.cfg"

@export var start_hour: float = 23.0
@export var activation_distance: float = 10.0
@export var deactivation_distance: float = 11.5

var atmosphere: Node
var distance_timer: Timer

var event_completed: bool = false
var activated_tonight: bool = false
var saved_position: float = 0.0
var lookup_attempts: int = 0


func _ready() -> void:
    var config := ConfigFile.new()

    if config.load(EVENT_FILE) == OK:
        event_completed = bool(
            config.get_value("event", "completed", false)
        )

        saved_position = float(
            config.get_value("event", "position", 0.0)
        )

    if event_completed:
        print("[HouseTV] Event already completed")
        return

    var wav := load(
        "res://assets/audio/ambience/residential/house_tv_dinner_sequence.wav"
    ) as AudioStreamWAV

    if wav == null:
        push_warning("[HouseTV] Audio unavailable")
        return

    wav = wav.duplicate() as AudioStreamWAV
    wav.loop_mode = AudioStreamWAV.LOOP_DISABLED

    stream = wav

    volume_db = -5.0
    unit_size = 3.0
    max_distance = 12.0

    finished.connect(complete_event)

    distance_timer = Timer.new()
    distance_timer.wait_time = 0.5
    distance_timer.timeout.connect(update_event)

    add_child(distance_timer)
    distance_timer.start()


func find_atmosphere() -> Node:
    for node in get_tree().root.find_children("*", "", true, false):
        var script := node.get_script() as Script

        if script != null:
            if script.resource_path == "res://scripts/environment/atmosphere.gd":
                return node

    return null


func update_event() -> void:
    if event_completed:
        return

    if not is_instance_valid(atmosphere):
        atmosphere = find_atmosphere()

        if atmosphere == null:
            lookup_attempts += 1

            if lookup_attempts >= 8:
                distance_timer.stop()
                push_warning("[HouseTV] Atmosphere unavailable")

            return

    var hour := float(atmosphere.get("current_hour"))

    if hour >= 6.0 and hour < start_hour:
        pause_event()
        activated_tonight = false
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        pause_event()
        return

    var distance_squared := global_position.distance_squared_to(
        camera.global_position
    )

    if playing:
        if distance_squared > deactivation_distance * deactivation_distance:
            pause_event()

        return

    if not activated_tonight and hour < start_hour:
        return

    if distance_squared <= activation_distance * activation_distance:
        activated_tonight = true

        var offset := clampf(
            saved_position,
            0.0,
            maxf(0.0, stream.get_length() - 0.05)
        )

        play(offset)


func pause_event() -> void:
    if not playing:
        return

    saved_position = get_playback_position()

    stop()
    save_progress()


func complete_event() -> void:
    event_completed = true
    saved_position = 0.0

    save_progress()

    distance_timer.stop()

    print("[HouseTV] Event fully completed")


func save_progress() -> void:
    var config := ConfigFile.new()

    config.set_value("event", "completed", event_completed)
    config.set_value("event", "position", saved_position)

    if config.save(EVENT_FILE) != OK:
        push_warning("[HouseTV] Unable to save event progress")


func _exit_tree() -> void:
    if playing and not event_completed:
        saved_position = get_playback_position()
        save_progress()
