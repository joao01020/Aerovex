extends CharacterBody3D

const PlayerFatigue = preload(
    "res://scripts/player/player_fatigue.gd"
)

const FatigueFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

signal fatigue_stage_changed(stage: int)

var fatigue := PlayerFatigue.new()

var fatigue_enabled := FatigueFeatures.enabled(
    "player-fatigue"
)

var fatigue_atmosphere: Node
var fatigue_timer: Timer

var fatigue_warnings_enabled := FatigueFeatures.enabled(
    "player-fatigue-warnings"
)

var rest_quality_enabled := FatigueFeatures.enabled(
    "player-rest-quality"
)

var last_warned_stage := 0
var fatigue_warning_layer: CanvasLayer
var fatigue_warning_label: Label
var fatigue_warning_timer: Timer


@export var walk_speed: float = 4.5
@export var sprint_speed: float = 7.0
@export var jump_velocity: float = 4.5
@export var acceleration: float = 20.0
@export var mouse_sensitivity: float = 0.002

var controls_enabled: bool = false

@export var controller_look_speed: float = 2.0

var hardware_controller: Node


@onready var inventory = $"../PlayerInventory"

var gravity: float = ProjectSettings.get_setting(
    "physics/3d/default_gravity"
)

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/PlayerCamera


func set_controls_enabled(enabled: bool) -> void:
    controls_enabled = enabled

    if enabled:
        camera.make_current()
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    else:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
    if inventory.inventory_open:
        return

    if not controls_enabled:
        return

    if event is InputEventMouseMotion:
        if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            return

        rotate_y(
            - event.relative.x * mouse_sensitivity
        )

        head.rotate_x(
            - event.relative.y * mouse_sensitivity
        )

        head.rotation.x = clampf(
            head.rotation.x,
            deg_to_rad(-89.0),
            deg_to_rad(89.0)
        )

    if event is InputEventMouseButton:
        if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    if event is InputEventKey:
        if event.pressed and event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta

    var direction := Vector3.ZERO

    if controls_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        if Input.is_physical_key_pressed(KEY_W):
            direction.z -= 1.0

        if Input.is_physical_key_pressed(KEY_S):
            direction.z += 1.0

        if Input.is_physical_key_pressed(KEY_A):
            direction.x -= 1.0

        if Input.is_physical_key_pressed(KEY_D):
            direction.x += 1.0

        if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
            velocity.y = jump_velocity

    if (
        controls_enabled
        and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
        and not inventory.inventory_open
    ):
        direction.x += get_hardware_axis("yaw")
        direction.z -= get_hardware_axis("throttle")

        update_hardware_camera(delta)

    direction = (
        global_transform.basis * direction.limit_length(1.0)
    )

    var speed := walk_speed

    if controls_enabled and Input.is_physical_key_pressed(KEY_SHIFT):
        speed = sprint_speed

        if fatigue_enabled:
            speed *= fatigue.sprint_multiplier

    elif fatigue_enabled:
        speed *= fatigue.walk_multiplier

    velocity.x = move_toward(
        velocity.x,
        direction.x * speed,
        acceleration * delta
    )

    velocity.z = move_toward(
        velocity.z,
        direction.z * speed,
        acceleration * delta
    )

    _move_with_jump_audio()


func set_hardware_controller(controller: Node) -> void:
    hardware_controller = controller


func get_hardware_axis(axis: String) -> float:
    if not controls_enabled:
        return 0.0

    if not is_instance_valid(hardware_controller):
        return 0.0

    if not hardware_controller.connected:
        return 0.0

    return float(hardware_controller.get(axis))


func update_hardware_camera(delta: float) -> void:
    var horizontal := get_hardware_axis("roll")
    var vertical := get_hardware_axis("pitch")

    rotate_y(
        - horizontal * controller_look_speed * delta
    )

    head.rotate_x(
        vertical * controller_look_speed * delta
    )

    head.rotation.x = clampf(
        head.rotation.x,
        deg_to_rad(-89.0),
        deg_to_rad(89.0)
    )


func _ready() -> void:
    if fatigue_enabled:
        call_deferred("_setup_fatigue")

    _initialize_jump_audio()
    call_deferred("_setup_footsteps")


func _setup_footsteps() -> void:
    if has_node("Footsteps"):
        return

    var footsteps = preload("res://scripts/player/player_footsteps.gd").new()
    footsteps.name = "Footsteps"
    add_child(footsteps)


var jump_audio_player: AudioStreamPlayer3D


func _initialize_jump_audio() -> void:
    jump_audio_player = preload(
        "res://scripts/player/player_jump_audio.gd"
    ).new()

    jump_audio_player.name = "PlayerJumpAudio"

    add_child(jump_audio_player)


func _move_with_jump_audio() -> void:
    var was_grounded := is_on_floor()
    var vertical_speed := velocity.y

    move_and_slide()

    if jump_audio_player == null:
        return

    var now_grounded := is_on_floor()

    if was_grounded and not now_grounded:
        if vertical_speed > 0.5:
            jump_audio_player.call("play_takeoff")

    elif not was_grounded and now_grounded:
        if vertical_speed < -1.25:
            jump_audio_player.call(
                "play_landing",
                absf(vertical_speed)
            )


func _setup_fatigue() -> void:
    fatigue_atmosphere = get_node_or_null(
        "../Atmosphere"
    )

    if not is_instance_valid(fatigue_atmosphere):
        return

    fatigue_timer = Timer.new()
    fatigue_timer.name = "FatigueTimer"
    fatigue_timer.wait_time = 0.5
    fatigue_timer.timeout.connect(_update_fatigue)

    add_child(fatigue_timer)

    if fatigue_warnings_enabled:
        _create_fatigue_warning()

    _update_fatigue()
    fatigue_timer.start()

    print("[PlayerFatigue] Enabled")


func _update_fatigue() -> void:
    if not is_instance_valid(fatigue_atmosphere):
        return

    var hour := float(
        fatigue_atmosphere.get("current_hour")
    )

    var previous_stage := fatigue.stage

    fatigue.update(hour)

    if fatigue_warnings_enabled:
        _update_fatigue_warning()

    if previous_stage != fatigue.stage:
        fatigue_stage_changed.emit(
            int(fatigue.stage)
        )

        print(
            "[PlayerFatigue] Status: ",
            fatigue.get_status(),
            " | Energy: ",
            snappedf(fatigue.energy, 0.1),
            " | Walk: ",
            fatigue.walk_multiplier,
            " | Sprint: ",
            fatigue.sprint_multiplier
        )


func get_fatigue_information() -> Dictionary:
    return fatigue.get_information()


func restore_player_rest(quality: float = 1.0) -> void:
    var previous_stage := fatigue.stage

    fatigue.restore_rest(
        quality if rest_quality_enabled else 1.0
    )

    last_warned_stage = 0

    if fatigue_warnings_enabled:
        if fatigue.rest_quality < 0.90:
            _show_fatigue_warning(
                "Dormir na rua foi uma péssima ideia. Ainda estou cansado."
            )
        else:
            _show_fatigue_warning(
                "Descansei bem. Estou pronto para mais uma noite."
            )

    if previous_stage != fatigue.stage:
        fatigue_stage_changed.emit(
            int(fatigue.stage)
        )


func _create_fatigue_warning() -> void:
    fatigue_warning_layer = CanvasLayer.new()
    fatigue_warning_layer.name = "FatigueWarnings"
    fatigue_warning_layer.layer = 20

    add_child(fatigue_warning_layer)

    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    fatigue_warning_layer.add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    fatigue_warning_label = Label.new()

    root.add_child(fatigue_warning_label)

    fatigue_warning_label.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER_BOTTOM
    )

    fatigue_warning_label.offset_left = -320.0
    fatigue_warning_label.offset_right = 320.0
    fatigue_warning_label.offset_top = -145.0
    fatigue_warning_label.offset_bottom = -90.0

    fatigue_warning_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    fatigue_warning_label.vertical_alignment = (
        VERTICAL_ALIGNMENT_CENTER
    )

    fatigue_warning_label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    fatigue_warning_label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    fatigue_warning_label.add_theme_font_size_override(
        "font_size", 19
    )

    fatigue_warning_label.add_theme_color_override(
        "font_color", Color("#e2e8f0")
    )

    fatigue_warning_label.add_theme_color_override(
        "font_outline_color", Color.BLACK
    )

    fatigue_warning_label.add_theme_constant_override(
        "outline_size", 5
    )

    fatigue_warning_label.hide()

    fatigue_warning_timer = Timer.new()
    fatigue_warning_timer.one_shot = true
    fatigue_warning_timer.wait_time = 5.0

    fatigue_warning_timer.timeout.connect(
        fatigue_warning_label.hide
    )

    add_child(fatigue_warning_timer)


func _show_fatigue_warning(message: String) -> void:
    if not is_instance_valid(fatigue_warning_label):
        return

    fatigue_warning_label.text = message
    fatigue_warning_label.show()
    fatigue_warning_timer.start()


func _update_fatigue_warning() -> void:
    var current_stage := int(fatigue.stage)

    if current_stage <= last_warned_stage:
        return

    last_warned_stage = current_stage

    match fatigue.stage:
        PlayerFatigue.Stage.DROWSY:
            _show_fatigue_warning(
                "Estou começando a sentir sono."
            )

        PlayerFatigue.Stage.TIRED:
            _show_fatigue_warning(
                "Estou ficando cansado. Melhor terminar o que estou fazendo."
            )

        PlayerFatigue.Stage.VERY_TIRED:
            _show_fatigue_warning(
                "Preciso voltar para casa e descansar."
            )

        PlayerFatigue.Stage.EXHAUSTED:
            _show_fatigue_warning(
                "Já está amanhecendo. Não posso ficar muito mais tempo acordado."
            )

        PlayerFatigue.Stage.CRITICAL:
            _show_fatigue_warning(
                "Mal consigo manter os olhos abertos."
            )
