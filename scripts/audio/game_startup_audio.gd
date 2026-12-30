extends Node

const AUDIO_PATH := (
    "res://assets/audio/ui/startup/"
    + "game_startup_signature.wav"
)

const PLAYBACK_THRESHOLD := 95.0

var _started := false
var _play_requested := false
var _played := false
var _ready_stream: AudioStreamWAV
var _poll_timer: Timer


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS

    call_deferred("_request_startup_audio")


func _request_startup_audio() -> void:
    if _started:
        return

    _started = true

    if not ResourceLoader.exists(AUDIO_PATH):
        push_warning("[StartupAudio] Audio unavailable")
        return

    var result := ResourceLoader.load_threaded_request(
        AUDIO_PATH,
        "AudioStreamWAV"
    )

    if result != OK:
        push_warning("[StartupAudio] Loading failed")
        return

    _poll_timer = Timer.new()

    _poll_timer.wait_time = 0.1
    _poll_timer.one_shot = false

    add_child(_poll_timer)

    _poll_timer.timeout.connect(_check_audio_ready)
    _poll_timer.start()

    _check_audio_ready()


func _check_audio_ready() -> void:
    var status := ResourceLoader.load_threaded_get_status(
        AUDIO_PATH
    )

    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        return

    if is_instance_valid(_poll_timer):
        _poll_timer.stop()
        _poll_timer.queue_free()
        _poll_timer = null

    if status != ResourceLoader.THREAD_LOAD_LOADED:
        push_warning("[StartupAudio] Resource loading failed")
        return

    var stream := ResourceLoader.load_threaded_get(
        AUDIO_PATH
    ) as AudioStreamWAV

    if stream == null:
        return

    _ready_stream = stream

    _try_play()


func notify_loading_progress(progress: float) -> void:
    if _play_requested or _played:
        return

    if progress < PLAYBACK_THRESHOLD:
        return

    _play_requested = true

    print("[StartupAudio] Loading reached ", progress, "%")

    _try_play()


func _try_play() -> void:
    if not _play_requested:
        return

    if _played:
        return

    if _ready_stream == null:
        return

    _played = true

    _ready_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED

    var player := AudioStreamPlayer.new()

    player.name = "StartupSignature"
    player.stream = _ready_stream
    _ready_stream = null

    player.volume_db = -3.0
    player.max_polyphony = 1
    player.autoplay = false

    if AudioServer.get_bus_index("UI") >= 0:
        player.bus = &"UI"
    else:
        player.bus = &"Master"

    add_child(player)

    player.finished.connect(
        player.queue_free,
        CONNECT_ONE_SHOT
    )

    player.play()

    print("[StartupAudio] Signature playing")
