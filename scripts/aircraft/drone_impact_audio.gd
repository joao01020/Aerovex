extends Node3D
## Bounded positional audio for weak/strong contacts and ground tumbles.

const COLLISION_PATH := "res://assets/audio/drone/drone_wall_impact_soft.wav"
const HEAVY_PATH := "res://assets/audio/drone/drone_hard_wall_impact_sparks.wav"
const SPARKS_PATH := "res://assets/audio/drone/drone_impact_sparks.wav"
const TUMBLE_PATH := "res://assets/audio/drone/drone_ground_tumble.wav"
const SCRAPE_PATH := "res://assets/audio/drone/drone_surface_scrape_runtime.wav"
const VOICE_COUNT := 3
const AUDIO_COOLDOWN_MS := 100
const TUMBLE_WINDOW_MS := 700
const MIN_AUDIO_IMPACT := 0.20
const HEAVY_IMPACT := 7.0

@export var hearing_distance: float = 60.0
@export_range(0.0, 1.0, 0.01) var spark_threshold_ratio: float = 0.40
@export var muted: bool = false:
    set(value):
        muted = value
        if muted:
            stop_all()

var impact_threshold: float = 1.5
var critical_impact: float = 15.0
var collision_stream: AudioStreamWAV
var heavy_stream: AudioStreamWAV
var scrape_stream: AudioStreamWAV
var scrape_player: AudioStreamPlayer3D
var sparks_stream: AudioStreamWAV
var tumble_stream: AudioStreamWAV
var voices: Array[AudioStreamPlayer3D] = []
var next_voice: int = 0
var last_impact_ms: int = -10000


func configure_thresholds(minimum: float, critical: float) -> void:
    impact_threshold = minimum
    critical_impact = critical


func _ready() -> void:
    collision_stream = load_one_shot(COLLISION_PATH)
    heavy_stream = load_one_shot(HEAVY_PATH)
    scrape_stream = load_one_shot(SCRAPE_PATH)
    if scrape_stream != null:
        scrape_player = AudioStreamPlayer3D.new()
        scrape_player.name = "ScrapeVoice"
        scrape_player.top_level = true
        scrape_player.max_polyphony = 1
        scrape_player.unit_size = 10.0
        scrape_player.max_distance = hearing_distance
        scrape_player.bus = &"Master"
        scrape_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
        add_child(scrape_player)
        scrape_player.stream = scrape_stream
    sparks_stream = load_one_shot(SPARKS_PATH)
    tumble_stream = load_one_shot(TUMBLE_PATH)

    if collision_stream == null and heavy_stream == null and sparks_stream == null and tumble_stream == null:
        return

    for index in range(VOICE_COUNT):
        var player := AudioStreamPlayer3D.new()
        player.name = "ImpactVoice%d" % (index + 1)
        player.top_level = true
        player.max_polyphony = 1
        player.unit_size = 10.0
        player.max_distance = hearing_distance
        player.bus = &"Master"
        player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
        add_child(player)
        voices.append(player)


func load_one_shot(path: String) -> AudioStreamWAV:
    if not ResourceLoader.exists(path):
        push_warning("[DroneImpactAudio] Sound unavailable: " + path)
        return null
    var stream := load(path) as AudioStreamWAV
    if stream == null:
        push_warning("[DroneImpactAudio] Invalid WAV: " + path)
        return null
    stream = stream.duplicate() as AudioStreamWAV
    stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
    return stream


func get_severity(intensity: float) -> float:
    return clampf(
        (intensity - MIN_AUDIO_IMPACT) / maxf(critical_impact - MIN_AUDIO_IMPACT, 0.001),
        0.0, 1.0
    )


func get_impact_stream(severity: float) -> AudioStreamWAV:
    # Fallback only; the old sparks recording already contains a collision.
    if severity >= spark_threshold_ratio and sparks_stream != null:
        return sparks_stream
    if collision_stream != null:
        return collision_stream
    if heavy_stream != null:
        return heavy_stream
    return tumble_stream if tumble_stream != null else sparks_stream


func get_impact_volume(severity: float, stream: AudioStreamWAV) -> float:
    var split := clampf(get_severity(HEAVY_IMPACT), 0.01, 0.99)
    if stream == heavy_stream:
        return lerpf(-3.0, 0.0, clampf((severity - split) / (1.0 - split), 0.0, 1.0))
    if stream == tumble_stream:
        return lerpf(-5.0, -1.0, severity)
    if stream == sparks_stream:
        return lerpf(-6.0, 0.0, severity)

    # The soft WAV is already 7 dB below the heavy WAV. Avoid double attenuation.
    return lerpf(-1.5, 1.0, clampf(severity / split, 0.0, 1.0))


func play_impact(intensity: float, world_position: Vector3, ground_or_tumble: bool = false) -> void:
    if muted or intensity < MIN_AUDIO_IMPACT or voices.is_empty():
        return

    var now := Time.get_ticks_msec()
    var elapsed := now - last_impact_ms
    if elapsed < AUDIO_COOLDOWN_MS:
        return

    var severity := get_severity(intensity)
    var stream: AudioStreamWAV = collision_stream

    if intensity >= HEAVY_IMPACT:
        stream = heavy_stream
    elif ground_or_tumble and elapsed <= TUMBLE_WINDOW_MS and tumble_stream != null:
        stream = tumble_stream

    if stream == null:
        stream = get_impact_stream(severity)
    if stream == null:
        return

    last_impact_ms = now
    var chosen := next_voice
    for offset in range(voices.size()):
        var candidate := (next_voice + offset) % voices.size()
        if not voices[candidate].playing:
            chosen = candidate
            break

    next_voice = (chosen + 1) % voices.size()
    var player := voices[chosen]
    player.stop()
    player.stream = stream
    player.global_position = world_position
    player.volume_db = get_impact_volume(severity, stream)
    player.pitch_scale = lerpf(1.03, 0.97, severity) * randf_range(0.97, 1.03)
    player.play()


func stop_all() -> void:
    stop_scrape()
    for player in voices:
        if is_instance_valid(player):
            player.stop()
    next_voice = 0
    last_impact_ms = -10000


# Single reusable one-shot. Sustained contact refreshes it only when needed.
func play_scrape(speed: float, world_position: Vector3) -> void:
    if muted or not is_instance_valid(scrape_player):
        return
    if speed < 0.40:
        stop_scrape()
        return
    scrape_player.global_position = world_position
    var load_ratio := clampf((speed - 0.40) / 5.0, 0.0, 1.0)
    scrape_player.volume_db = lerpf(-8.0, 0.0, load_ratio)
    scrape_player.pitch_scale = lerpf(0.90, 1.12, load_ratio)
    if not scrape_player.playing:
        scrape_player.play()


func stop_scrape() -> void:
    if is_instance_valid(scrape_player) and scrape_player.playing:
        scrape_player.stop()
