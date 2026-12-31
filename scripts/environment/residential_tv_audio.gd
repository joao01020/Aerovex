extends AudioStreamPlayer3D
## One narrative event; no day/night dependency.
const SAVE_PATH := "user://residence_a_investigation_choice.cfg"
const PREVIOUS_PATH := "user://residence_a_investigation_second.cfg"
const AUDIO_PATH := "res://assets/audio/ambience/residential/nogueira_02_mensagem.wav"
const MarkerState = preload("res://scripts/investigations/investigation_marker_state.gd")

signal investigation_intro_finished
signal investigation_continued
signal investigation_deferred

@export var start_hour: float = 23.0 # Legacy scene property.
@export var activation_distance: float = 10.0
@export var deactivation_distance: float = 11.5

var intro_requested := false
var event_completed := false
var choice_state := "ready" # ready, playing, pending, deferred, continued
var resume_position := 0.0
var interaction: Node
var choice_layer: CanvasLayer
var choice_panel: PanelContainer
var choice_timer: Timer

func _ready() -> void:
    add_to_group("residence_a_intro_audio")
    set_process_input(false)
    autoplay = false
    stop()
    stream = null
    volume_db = -5.0
    unit_size = 3.0
    max_distance = 12.0
    finished.connect(_on_audio_finished)
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        choice_state = str(config.get_value("event", "state", "ready"))
        resume_position = maxf(0.0, float(config.get_value("event", "position", 0.0)))
        if choice_state == "playing":
            choice_state = "ready" # Resume only after explicit interaction.
    else:
        var previous := ConfigFile.new()
        if previous.load(PREVIOUS_PATH) == OK and (bool(previous.get_value("event", "started", false)) or bool(previous.get_value("event", "completed", false))):
            choice_state = "pending"
    if choice_state not in ["ready", "pending", "deferred", "continued"]:
        choice_state = "ready"
    _sync_flags()

func _sync_flags() -> void:
    intro_requested = choice_state != "ready"
    event_completed = choice_state in ["pending", "deferred", "continued"]
    if MarkerState.sync_nogueira_phase(choice_state):
        get_tree().call_group("investigation_marker_renderers", "_on_investigation_marker_changed", "residence_a")

func bind_interaction(controller: Node) -> void:
    interaction = controller
    if choice_state == "pending" and not MarkerState.is_finished("residence_a"):
        _arm_choice()

func needs_interaction() -> bool:
    return choice_state in ["ready", "deferred"]

func has_continued() -> bool:
    return choice_state == "continued"

func request_investigation_intro() -> String:
    if MarkerState.is_finished("residence_a"):
        return ""
    if choice_state == "deferred":
        if _transition("pending"):
            _arm_choice()
        return ""
    if choice_state == "pending":
        _arm_choice()
        return ""
    if choice_state != "ready":
        return ""
    if not ResourceLoader.exists(AUDIO_PATH):
        return "Áudio indisponível."
    var wav := load(AUDIO_PATH) as AudioStreamWAV
    if wav == null:
        return "Áudio indisponível."
    var copy := wav.duplicate() as AudioStreamWAV
    copy.loop_mode = AudioStreamWAV.LOOP_DISABLED
    stream = copy
    if not _transition("playing"):
        return "Não foi possível salvar o progresso."
    play(clampf(resume_position, 0.0, maxf(0.0, stream.get_length() - 0.05)))
    print("[Nogueira] Conversation started by interaction.")
    return ""

func _on_audio_finished() -> void:
    if choice_state != "playing":
        return
    resume_position = 0.0
    if not _transition("pending"):
        # Playback has finished even if storage temporarily fails.
        choice_state = "pending"
        _sync_flags()
    stream = null
    investigation_intro_finished.emit()
    _arm_choice()

func _transition(next: String) -> bool:
    var old := choice_state
    choice_state = next
    if not _save():
        choice_state = old
        return false
    _sync_flags()
    return true

func _save() -> bool:
    var config := ConfigFile.new()
    config.set_value("event", "state", choice_state)
    config.set_value("event", "position", resume_position)
    if config.save(SAVE_PATH) != OK:
        push_warning("[Nogueira] Could not save investigation choice.")
        return false
    return true

func _exit_tree() -> void:
    if choice_state == "playing":
        resume_position = get_playback_position()
        _save()

func _build_choice() -> void:
    choice_layer = CanvasLayer.new()
    choice_layer.layer = 16
    add_child(choice_layer)
    choice_panel = PanelContainer.new()
    choice_layer.add_child(choice_panel)
    choice_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    choice_panel.offset_left = -220
    choice_panel.offset_right = 220
    choice_panel.offset_top = -158
    choice_panel.offset_bottom = -35
    choice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#14232e")
    style.border_color = Color("#52736c")
    style.set_border_width_all(1)
    style.set_corner_radius_all(10)
    style.content_margin_top = 12
    style.content_margin_bottom = 12
    style.content_margin_left = 18
    style.content_margin_right = 18
    choice_panel.add_theme_stylebox_override("panel", style)
    var content := VBoxContainer.new()
    content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_theme_constant_override("separation", 8)
    choice_panel.add_child(content)
    _label(content, "Continuar investigando?", 20, Color("#e7f2f3"))
    _label(content, "[1] Continuar     [2] Deixar para depois", 16, Color("#7fffd0"))
    choice_panel.hide()

func _label(parent: Control, message: String, size_px: int, color: Color) -> void:
    var label := Label.new()
    label.text = message
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)

func _arm_choice() -> void:
    if not is_instance_valid(choice_panel):
        _build_choice()
    if not is_instance_valid(choice_timer):
        choice_timer = Timer.new()
        choice_timer.wait_time = 0.25
        choice_timer.timeout.connect(_refresh_choice)
        add_child(choice_timer)
    if choice_timer.is_stopped():
        choice_timer.start()
    _refresh_choice()

func _can_choose() -> bool:
    if choice_state != "pending" or MarkerState.is_finished("residence_a"):
        return false
    if not is_instance_valid(interaction):
        return false
    var player = interaction.get("player")
    var inventory = interaction.get("inventory")
    if not is_instance_valid(player) or not is_instance_valid(inventory):
        return false
    return bool(player.controls_enabled) and not inventory.inventory_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and global_position.distance_squared_to(player.global_position) <= activation_distance * activation_distance

func _refresh_choice() -> void:
    if choice_state != "pending" or MarkerState.is_finished("residence_a"):
        _hide_choice()
        return
    var available := _can_choose()
    choice_panel.visible = available
    set_process_input(available)

func _hide_choice() -> void:
    if is_instance_valid(choice_panel):
        choice_panel.hide()
    if is_instance_valid(choice_timer):
        choice_timer.stop()
    set_process_input(false)

func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo or not _can_choose():
        return
    match event.physical_keycode:
        KEY_1, KEY_KP_1:
            if choose(true):
                get_viewport().set_input_as_handled()
        KEY_2, KEY_KP_2:
            if choose(false):
                get_viewport().set_input_as_handled()

func choose(continuing: bool) -> bool:
    if choice_state != "pending" or MarkerState.is_finished("residence_a"):
        return false
    if not _transition("continued" if continuing else "deferred"):
        return false
    _hide_choice()
    if continuing:
        investigation_continued.emit()
    else:
        investigation_deferred.emit()
    return true
