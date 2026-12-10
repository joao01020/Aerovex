extends CanvasLayer

var root: Control
var drone_slot: Button
var details: Label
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

    background.color = Color(0.02, 0.03, 0.05, 0.85)

    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var panel := PanelContainer.new()
    root.add_child(panel)

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    panel.offset_left = -300
    panel.offset_right = 300
    panel.offset_top = -290
    panel.offset_bottom = 290

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#141a22")
    style.border_color = Color("#394550")
    style.set_border_width_all(1)
    style.set_corner_radius_all(8)
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 20
    style.content_margin_bottom = 20

    panel.add_theme_stylebox_override("panel", style)

    var layout := VBoxContainer.new()
    panel.add_child(layout)

    layout.add_theme_constant_override("separation", 12)

    var heading := Label.new()
    layout.add_child(heading)

    heading.text = "INVENTORY"
    heading.add_theme_font_size_override("font_size", 28)

    var subtitle := Label.new()
    layout.add_child(subtitle)
    subtitle.text = "EQUIPMENT"

    var grid := GridContainer.new()
    layout.add_child(grid)

    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)

    for i in range(12):
        var slot := Button.new()
        grid.add_child(slot)

        slot.custom_minimum_size = Vector2(128, 100)
        slot.focus_mode = Control.FOCUS_NONE
        slot.text = "%02d" % (i + 1)

        if i == 0:
            drone_slot = slot
            slot.pressed.connect(on_drone_selected)
        else:
            slot.disabled = true

    layout.add_child(HSeparator.new())

    details = Label.new()
    layout.add_child(details)

    details.add_theme_font_size_override("font_size", 16)

    var instructions := Label.new()
    layout.add_child(instructions)

    instructions.text = "TAB / ESC - Close inventory"
    instructions.modulate = Color("#8c99a6")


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
        if event.physical_keycode == KEY_ESCAPE:
            close_inventory()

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


func close_inventory() -> void:
    inventory.inventory_open = false

    root.hide()

    Input.mouse_mode = previous_mouse_mode

    refresh()


func on_drone_selected() -> void:
    inventory.toggle_drone_selection()


func refresh() -> void:
    drone_slot.disabled = not inventory.has_drone()

    if inventory.has_drone():
        drone_slot.text = "01\nDRONE"

        var integrity: float = drone.get_integrity()

        details.text = (
            "Quadcopter | Integrity: %.0f%%" % integrity
        )

        if inventory.is_drone_selected():
            drone_slot.modulate = Color("#80d9ad")
            details.text += "\nSELECTED"
        else:
            drone_slot.modulate = Color.WHITE
            details.text += "\nSTORED"

    else:
        drone_slot.text = "01"
        drone_slot.modulate = Color.WHITE
        details.text = "No equipment stored"

    quick_slot.text = "[1] DRONE  |  [0] Unequip"


func _process(_delta: float) -> void:
    quick_slot.visible = (
        player.controls_enabled
        and not inventory.inventory_open
        and inventory.is_drone_selected()
    )
