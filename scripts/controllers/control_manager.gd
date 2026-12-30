extends Node

signal drone_mode_entered
signal drone_mode_exited

const HardwareBridgeManager = preload(
    "res://scripts/hardware/hardware_bridge_manager.gd"
)

var hardware_bridge_manager: HardwareBridgeManager


const HardwareController = preload(
    "res://scripts/hardware/hardware_controller.gd"
)

var hardware_controller: HardwareController

const HardwareNotification = preload(
    "res://scripts/ui/hardware_notification.gd"
)

var hardware_notification: HardwareNotification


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

    hardware_controller = HardwareController.new()
    hardware_controller.name = "HardwareController"

    add_child(hardware_controller)

    drone.set_hardware_controller(hardware_controller)
    player.set_hardware_controller(hardware_controller)

    hardware_controller.arm_requested.connect(
        on_hardware_arm_requested
    )

    hardware_controller.button_clicked.connect(
        on_hardware_button_clicked
    )

    hardware_notification = HardwareNotification.new()
    hardware_notification.name = "HardwareNotification"

    add_child(hardware_notification)

    hardware_controller.connection_changed.connect(
        hardware_notification.display_connection
    )

    hardware_bridge_manager = HardwareBridgeManager.new()
    hardware_bridge_manager.name = "HardwareBridgeManager"

    add_child(hardware_bridge_manager)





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
    var was_drone := current_mode == ControlMode.DRONE
    current_mode = ControlMode.PLAYER

    drone.set_controls_enabled(false)
    camera_manager.set_process_unhandled_key_input(false)

    player.set_controls_enabled(true)
    flight_hud.hide()

    print("[Controls] Player mode")

    if was_drone:
        drone_mode_exited.emit()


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
    drone_mode_entered.emit()


func on_hardware_arm_requested() -> void:
    if current_mode != ControlMode.DRONE:
        return

    if not drone.controls_enabled:
        return

    if drone.is_stored() or drone.reset_requested:
        return

    drone.toggle_arming()


func on_hardware_button_clicked() -> void:
    if current_mode != ControlMode.PLAYER:
        return

    if $"../PlayerInventory".inventory_open:
        var radial := get_tree().get_first_node_in_group(
            "radial_inventory"
        )

        if is_instance_valid(radial):
            radial.confirm_hardware_selection()

        return


    if not player.controls_enabled:
        return

    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    if $"../PlayerInventory".inventory_open:
        return

    var interaction = $"../InteractionController"

    interaction.interaction_requested = true


func _process(_delta: float) -> void:
    if not is_instance_valid(hardware_controller):
        return

    if not hardware_controller.connected:
        return

    if current_mode != ControlMode.PLAYER:
        return

    if not $"../PlayerInventory".inventory_open:
        return

    var radial := get_tree().get_first_node_in_group(
        "radial_inventory"
    )

    if not is_instance_valid(radial):
        return

    var direction := Vector2(
        hardware_controller.roll,
        -hardware_controller.pitch
    )

    radial.update_hardware_selection(direction)
