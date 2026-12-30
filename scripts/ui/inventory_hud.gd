extends CanvasLayer

var root: Control
const RadialInventory = preload(
    "res://scripts/ui/radial_inventory.gd"
)

var wheel: RadialInventory
var animation: Tween

@onready var tutorial = $"../TutorialService"
var quick_slot: Label
var previous_mouse_mode: int

@onready var player = $"../Player"
@onready var inventory = $"../PlayerInventory"
@onready var drone = $"../Drone"


func _ready() -> void:
    create_inventory()
    create_quick_slot()

    inventory.inventory_changed.connect(refresh)
    inventory.selection_changed.connect(refresh)

    root.hide()
    refresh()


func create_inventory() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var background := ColorRect.new()
    root.add_child(background)

    background.color = Color(0.02, 0.03, 0.05, 0.32)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE

    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    wheel = RadialInventory.new()
    root.add_child(wheel)

    wheel.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    wheel.offset_left = -180
    wheel.offset_right = 180
    wheel.offset_top = -180
    wheel.offset_bottom = 180

    wheel.pivot_offset = Vector2(180, 180)

    wheel.drone_pressed.connect(on_drone_selected)


func create_quick_slot() -> void:
    quick_slot = Label.new()
    add_child(quick_slot)

    quick_slot.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER_BOTTOM
    )

    quick_slot.offset_left = -140
    quick_slot.offset_right = 140
    quick_slot.offset_top = -70
    quick_slot.offset_bottom = -20

    quick_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    quick_slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    quick_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

    quick_slot.add_theme_font_size_override("font_size", 18)
    quick_slot.add_theme_constant_override("outline_size", 6)


func _input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    if not player.controls_enabled:
        return

    if event.physical_keycode == KEY_TAB:
        toggle_inventory()
        get_viewport().set_input_as_handled()
        return

    if inventory.inventory_open:
        match event.physical_keycode:
            KEY_ESCAPE:
                close_inventory()

            KEY_1:
                inventory.select_drone()

            KEY_0:
                inventory.clear_selection()

        get_viewport().set_input_as_handled()
        return

    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    match event.physical_keycode:
        KEY_1:
            inventory.toggle_drone_selection()
            get_viewport().set_input_as_handled()

        KEY_0:
            inventory.clear_selection()
            get_viewport().set_input_as_handled()


func toggle_inventory() -> void:
    if inventory.inventory_open:
        close_inventory()
    else:
        open_inventory()


func open_inventory() -> void:
    previous_mouse_mode = Input.mouse_mode

    inventory.inventory_open = true
    player.velocity.x = 0.0
    player.velocity.z = 0.0

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    root.show()
    refresh()

    if animation != null and animation.is_valid():
        animation.kill()

    wheel.scale = Vector2(0.90, 0.90)
    wheel.modulate.a = 0.0

    animation = create_tween()
    animation.set_parallel(true)

    animation.tween_property(
        wheel, "scale", Vector2.ONE, 0.15
    )

    animation.tween_property(
        wheel, "modulate:a", 1.0, 0.15
    )


func close_inventory() -> void:
    inventory.inventory_open = false

    if animation != null and animation.is_valid():
        animation.kill()

    root.hide()
    wheel.clear_hover()

    Input.mouse_mode = previous_mouse_mode

    refresh()


func on_drone_selected() -> void:
    inventory.select_drone()


func refresh() -> void:
    var integrity: float = 0.0

    if inventory.has_drone():
        integrity = drone.get_integrity()

    wheel.update_equipment(
        inventory.has_drone(),
        inventory.is_drone_selected(),
        integrity
    )

    wheel.update_mission_items(
        inventory.has_mission_item("mission_02_usb")
    )

    wheel.update_esp32(
        inventory.has_equipment("board-001")
    )

    quick_slot.text = "[1] Drone  |  [0] Desequipar"


func _process(_delta: float) -> void:
    var highlight: bool = (
        inventory.inventory_open
        and tutorial.get_guidance_step()
            == tutorial.Step.SELECT_DRONE
    )

    if wheel.tutorial_highlight != highlight:
        wheel.tutorial_highlight = highlight
        wheel.queue_redraw()

    quick_slot.visible = (
        player.controls_enabled
        and not inventory.inventory_open
        and inventory.is_drone_selected()
    )
