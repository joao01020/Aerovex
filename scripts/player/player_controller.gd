extends CharacterBody3D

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
