extends CanvasLayer

const BACKGROUND := Color("#101720")
const PANEL := Color("#19232f")
const BORDER := Color("#354453")
const ACCENT := Color("#79b8e5")

const APPLICATIONS := [
    "Contratos",
    "Loja",
    "Financas",
    "Terminal",
    "Dispositivos",
    "Arquivos",
    "Navegador",
    "Mensagens",
    "Configuracoes"
]

var desktop_open: bool = false

var root: Control
var application_window: PanelContainer
var application_title: Label
var application_content: Label

@onready var player = $"../Player"
@onready var inventory = $"../PlayerInventory"


func _ready() -> void:
    add_to_group("computer_desktop")

    create_desktop()

    root.hide()

    print("[Computer] Aerovex OS initialized")


func create_desktop() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var background := ColorRect.new()
    background.color = BACKGROUND

    root.add_child(background)

    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    create_header()
    create_application_grid()
    create_taskbar()
    create_application_window()


func create_header() -> void:
    var header := Label.new()

    header.text = "AEROVEX OS"
    header.position = Vector2(36, 24)

    header.add_theme_font_size_override(
        "font_size", 28
    )

    header.add_theme_color_override(
        "font_color", ACCENT
    )

    root.add_child(header)

    var subtitle := Label.new()

    subtitle.text = "Personal computing environment"
    subtitle.position = Vector2(38, 65)
    subtitle.modulate = Color("#8294a6")

    root.add_child(subtitle)


func create_application_grid() -> void:
    var grid := GridContainer.new()

    root.add_child(grid)

    grid.position = Vector2(36, 125)
    grid.columns = 3

    grid.add_theme_constant_override(
        "h_separation", 14
    )

    grid.add_theme_constant_override(
        "v_separation", 14
    )

    for app in APPLICATIONS:
        var button := Button.new()

        button.text = app
        button.custom_minimum_size = Vector2(145, 100)
        button.focus_mode = Control.FOCUS_NONE

        button.add_theme_stylebox_override(
            "normal", create_style(PANEL)
        )

        button.add_theme_stylebox_override(
            "hover", create_style(Color("#293d50"))
        )

        button.add_theme_stylebox_override(
            "pressed", create_style(Color("#36566e"))
        )

        button.pressed.connect(
            open_application.bind(app)
        )

        grid.add_child(button)


func create_taskbar() -> void:
    var taskbar := PanelContainer.new()

    root.add_child(taskbar)

    taskbar.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_WIDE
    )

    taskbar.offset_top = -54

    taskbar.add_theme_stylebox_override(
        "panel", create_style(PANEL)
    )

    var layout := HBoxContainer.new()
    taskbar.add_child(layout)

    var home := Button.new()

    home.text = "Aerovex"
    home.custom_minimum_size = Vector2(120, 36)

    home.pressed.connect(close_application)

    layout.add_child(home)

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    layout.add_child(spacer)

    var exit_button := Button.new()

    exit_button.text = "Sair [ESC]"
    exit_button.custom_minimum_size = Vector2(140, 36)

    exit_button.pressed.connect(close_desktop)

    layout.add_child(exit_button)


func create_application_window() -> void:
    application_window = PanelContainer.new()

    root.add_child(application_window)

    application_window.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    application_window.offset_left = -280
    application_window.offset_right = 280
    application_window.offset_top = -180
    application_window.offset_bottom = 180

    application_window.add_theme_stylebox_override(
        "panel", create_style(PANEL)
    )

    var layout := VBoxContainer.new()

    application_window.add_child(layout)

    layout.add_theme_constant_override(
        "separation", 18
    )

    var titlebar := HBoxContainer.new()
    layout.add_child(titlebar)

    application_title = Label.new()

    application_title.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    application_title.add_theme_font_size_override(
        "font_size", 22
    )

    titlebar.add_child(application_title)

    var close_button := Button.new()

    close_button.text = "X"
    close_button.custom_minimum_size = Vector2(40, 32)

    close_button.pressed.connect(close_application)

    titlebar.add_child(close_button)

    layout.add_child(HSeparator.new())

    application_content = Label.new()

    application_content.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    application_content.size_flags_vertical = (
        Control.SIZE_EXPAND_FILL
    )

    layout.add_child(application_content)

    application_window.hide()


func create_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()

    style.bg_color = color
    style.border_color = BORDER

    style.set_border_width_all(1)
    style.set_corner_radius_all(6)

    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 8
    style.content_margin_bottom = 8

    return style


func open_application(app: String) -> void:
    application_title.text = app

    application_content.text = (
        "Aplicativo: " + app
        + "\n\nModulo em desenvolvimento."
    )

    application_window.show()

    print("[Computer] Application opened: ", app)


func close_application() -> void:
    application_window.hide()


func open_desktop() -> void:
    if desktop_open:
        return

    if not player.controls_enabled:
        return

    if inventory.inventory_open:
        return

    desktop_open = true

    player.velocity.x = 0.0
    player.velocity.z = 0.0

    player.set_controls_enabled(false)

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    close_application()

    root.show()

    print("[Computer] Desktop opened")


func close_desktop() -> void:
    if not desktop_open:
        return

    desktop_open = false

    close_application()
    root.hide()

    player.set_controls_enabled(true)

    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    print("[Computer] Desktop closed")


func _input(event: InputEvent) -> void:
    if not desktop_open:
        return

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_ESCAPE:
                close_desktop()

        get_viewport().set_input_as_handled()
