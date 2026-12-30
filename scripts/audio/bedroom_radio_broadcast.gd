extends Node3D

signal radio_intro_dismissed

const AUDIO_PATH := "res://assets/audio/ambience/residential/city_news_radio_90s_interference.ogg"
const SESSION_KEY := &"bedroom_city_news_started"
const CHECK_INTERVAL := 0.25
const ENTER_DISTANCE_SQ := 12.0 * 12.0
const EXIT_DISTANCE_SQ := 14.0 * 14.0
const STARTUP_TIMEOUT_MS := 15000

var timer: Timer
var speaker: AudioStreamPlayer3D
var gate_wait_started := -1
var requested := false
var broadcast_started := -1
var duration := 0.0
var radio_enabled := true
var radio_intro_was_dismissed := false


func _ready() -> void:
    if DisplayServer.get_name() == "headless" or "--benchmark-auto" in OS.get_cmdline_user_args():
        queue_free()
        return

    _setup_timer()

    if not is_queued_for_deletion():
        add_to_group("bedroom_radio_intro_source")
        call_deferred("_register_radio_intro")


func _register_radio_intro() -> void:
    if is_queued_for_deletion() or radio_intro_was_dismissed or not radio_enabled:
        return

    var tutorial := get_tree().get_first_node_in_group("tutorial_service")
    if is_instance_valid(tutorial) and tutorial.has_method("register_radio_intro"):
        tutorial.call("register_radio_intro", self)


func _setup_timer() -> void:
    if get_tree().root.has_meta(SESSION_KEY):
        queue_free()
        return

    process_mode = Node.PROCESS_MODE_PAUSABLE
    timer = Timer.new()
    timer.wait_time = CHECK_INTERVAL
    timer.timeout.connect(_tick)
    add_child(timer)
    timer.start()


func _tick() -> void:
    if broadcast_started >= 0:
        _update_proximity()
        return

    if requested:
        _check_stream()
        return

    if get_tree().root.has_meta(SESSION_KEY):
        _finish()
        return

    if not _startup_completed():
        return

    if not ResourceLoader.exists(AUDIO_PATH):
        push_warning("[BedroomRadio] News audio unavailable.")
        _finish()
        return

    var result := ResourceLoader.load_threaded_request(
        AUDIO_PATH, "AudioStreamOggVorbis"
    )

    if result != OK:
        push_warning("[BedroomRadio] News audio request failed.")
        _finish()
        return

    get_tree().root.set_meta(SESSION_KEY, true)
    requested = true


func _startup_completed() -> bool:
    var controller := get_node_or_null("/root/StartupController")
    if controller == null:
        _finish()
        return false

    if bool(controller.get("is_loading")) or get_tree().paused:
        return false

    var startup := get_node_or_null("/root/GameStartupAudio")
    if startup == null:
        _finish()
        return false

    # The startup autoload frees this player after its finished signal.
    if bool(startup.get("_played")):
        return startup.get_node_or_null("StartupSignature") == null

    if gate_wait_started < 0:
        gate_wait_started = Time.get_ticks_msec()

    if Time.get_ticks_msec() - gate_wait_started >= STARTUP_TIMEOUT_MS:
        push_warning("[BedroomRadio] Startup signature did not play; news skipped.")
        _finish()

    return false


func _check_stream() -> void:
    var status := ResourceLoader.load_threaded_get_status(AUDIO_PATH)
    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        return

    if status != ResourceLoader.THREAD_LOAD_LOADED:
        push_warning("[BedroomRadio] News audio loading failed.")
        _finish()
        return

    var imported := ResourceLoader.load_threaded_get(
        AUDIO_PATH
    ) as AudioStreamOggVorbis

    if imported == null:
        _finish()
        return

    var stream := imported.duplicate() as AudioStreamOggVorbis
    stream.loop = false
    duration = stream.get_length()

    if duration <= 0.0:
        _finish()
        return

    speaker = AudioStreamPlayer3D.new()
    speaker.name = "RadioSpeaker"
    speaker.stream = stream
    speaker.volume_db = 0.0
    speaker.unit_size = 5.0
    speaker.max_distance = 14.0
    speaker.max_polyphony = 1
    speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    speaker.attenuation_filter_db = 0.0
    speaker.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    add_child(speaker)
    speaker.finished.connect(_finish)

    broadcast_started = Time.get_ticks_msec()
    _register_radio_intro()
    print("[BedroomRadio] City news broadcast started (one shot).")
    _update_proximity()


func set_radio_enabled(enabled: bool) -> void:
    if radio_enabled == enabled or is_queued_for_deletion():
        return

    radio_enabled = enabled
    if not enabled:
        radio_intro_was_dismissed = true
        radio_intro_dismissed.emit()
    print("[BedroomRadio] Power ", "ON" if enabled else "OFF")

    # Before the startup gate opens, just remember the power state.
    if broadcast_started < 0:
        return

    if enabled:
        timer.start(CHECK_INTERVAL)
        _update_proximity()
    else:
        speaker.stop()
        _update_proximity()


func _update_proximity() -> void:
    var elapsed := float(Time.get_ticks_msec() - broadcast_started) / 1000.0

    if elapsed >= duration:
        _finish()
        return

    if not radio_enabled:
        # No decoding and no proximity polling while powered off.
        if speaker.playing:
            speaker.stop()
        # Reuse the existing timer to expire the live broadcast.
        timer.start(maxf(0.001, duration - elapsed))
        return

    var world := get_tree().current_scene
    var player: Node3D = null

    if is_instance_valid(world):
        player = world.get_node_or_null("Player") as Node3D

    var limit := EXIT_DISTANCE_SQ if speaker.playing else ENTER_DISTANCE_SQ
    var nearby := is_instance_valid(player)

    if nearby:
        nearby = player.global_position.distance_squared_to(global_position) <= limit

    var camera := get_viewport().get_camera_3d()
    if nearby and camera != null:
        nearby = camera.global_position.distance_squared_to(global_position) <= limit

    if not nearby:
        if speaker.playing:
            speaker.stop()
        return

    if not speaker.playing:
        # Resume the live timeline, never replay the introduction.
        speaker.play(elapsed)


func _finish() -> void:
    if is_instance_valid(timer):
        timer.stop()
    if is_instance_valid(speaker):
        speaker.stop()
        speaker.stream = null
    if broadcast_started >= 0:
        print("[BedroomRadio] City news broadcast finished.")
    queue_free()
