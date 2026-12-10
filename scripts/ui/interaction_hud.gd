extends CanvasLayer

var root: Control
var prompt: Label
var inventory_label: Label

@onready var player = $"../Player"
@onready var inventory = $"../PlayerInventory"
@onready var interaction = $"../InteractionController"


func _ready() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var crosshair := Label.new()
    root.add_child(crosshair)

    crosshair.text = "+"
    crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE

    crosshair.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    crosshair.offset_left = -15
    crosshair.offset_right = 15
    crosshair.offset_top = -15
    crosshair.offset_bottom = 15

    prompt = Label.new()
    root.add_child(prompt)

    prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE

    prompt.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    prompt.offset_left = -220
    prompt.offset_right = 220
    prompt.offset_top = 45
    prompt.offset_bottom = 80

    prompt.add_theme_font_size_override("font_size", 20)
    prompt.add_theme_constant_override("outline_size", 6)

    inventory_label = Label.new()
    root.add_child(inventory_label)

    inventory_label.position = Vector2(20, 20)
    inventory_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    inventory_label.add_theme_font_size_override("font_size", 16)
    inventory_label.add_theme_constant_override("outline_size", 5)


func _process(_delta: float) -> void:
    root.visible = (
        player.controls_enabled
        and not inventory.inventory_open
    )

    inventory_label.hide()

    var message: String = interaction.interaction_message

    if message in [
        "[E] Recolher drone",
        "[E] Posicionar drone"
    ]:
        prompt.text = message
    else:
        prompt.text = ""
