extends Node

enum ControlMode {
    PLAYER,
    DRONE
}

var current_mode: ControlMode = ControlMode.PLAYER

@onready var player = $"../Player"
@onready var drone = $"../Drone"
@onready var camera_manager = $"../CameraManager"
@onready var flight_hud: CanvasLayer = $"../HUD"


func _ready() -> void:
    activate_player()


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    if event.physical_keycode == KEY_V:
        if current_mode == ControlMode.PLAYER:
            activate_drone()
        else:
            activate_player()

        get_viewport().set_input_as_handled()


func activate_player() -> void:
    current_mode = ControlMode.PLAYER

    drone.set_controls_enabled(false)
    camera_manager.set_process_unhandled_key_input(false)

    player.set_controls_enabled(true)
    flight_hud.hide()

    print("[Controls] Player mode")


func activate_drone() -> void:
    var desktop := get_tree().get_first_node_in_group(
        "computer_desktop"
    )

    if is_instance_valid(desktop):
        if desktop.get("desktop_open"):
            return

    if $"../PlayerInventory".inventory_open:
        return

    if drone.is_stored():
        print("[Controls] Deploy the drone first")
        return

    current_mode = ControlMode.DRONE

    player.set_controls_enabled(false)
    drone.set_controls_enabled(true)

    camera_manager.set_process_unhandled_key_input(true)
    camera_manager.fpv_enabled = true
    camera_manager.fpv_camera.make_current()

    flight_hud.show()

    print("[Controls] Drone mode")
