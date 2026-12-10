extends CanvasLayer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const Registry = preload(
    "res://scripts/computer/application_registry.gd"
)

const VirtualFilesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

const TerminalApp = preload(
    "res://scripts/computer/applications/terminal.gd"
)

const BrowserApp = preload(
    "res://scripts/computer/applications/browser.gd"
)

const FileManagerApp = preload(
    "res://scripts/computer/applications/file_manager.gd"
)

const DeviceManager = preload(
    "res://scripts/computer/core/device_manager.gd"
)

const DevicesApp = preload(
    "res://scripts/computer/applications/devices.gd"
)

const ESP32 = preload(
    "res://scripts/electronics/microcontrollers/esp32.gd"
)

const ContractsApp = preload(
    "res://scripts/computer/applications/contracts.gd"
)

var device_manager = DeviceManager.new()

var filesystem = VirtualFilesystem.new()
var application_host: VBoxContainer
var active_application: Control

var desktop_open: bool = false

var root: Control
var clock_label: Label
var launcher: PanelContainer

var application_window: PanelContainer
var application_title: Label
var application_content: Label

var dragging: bool = false
var maximized: bool = false
var restore_rect: Rect2

@onready var player = $"../Player"
@onready var inventory = $"../PlayerInventory"
@onready var atmosphere = $"../Atmosphere"
@onready var mission_service = $"../MissionService"


func _ready() -> void:
    add_to_group("computer_desktop")

    device_manager.register_device(
        ESP32.new("drone-001", "ESP32 - Drone")
    )

    device_manager.register_device(
        ESP32.new("board-001", "ESP32 - DevKit")
    )

    create_desktop()

    root.hide()

    print("[Computer] Desktop initialized")


func _process(_delta: float) -> void:
    if desktop_open:
        clock_label.text = atmosphere.get_world_time()


func create_desktop() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var wallpaper := TextureRect.new()

    root.add_child(wallpaper)

    wallpaper.texture = preload(
        "res://assets/computer/wallpapers/default.svg"
    )

    wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    wallpaper.stretch_mode = (
        TextureRect.STRETCH_KEEP_ASPECT_COVERED
    )

    wallpaper.mouse_filter = Control.MOUSE_FILTER_STOP

    wallpaper.gui_input.connect(on_wallpaper_input)

    wallpaper.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    create_application_window()
    create_launcher()
    create_top_bar()
    create_dock()


func make_icon_button(
    id: String,
    description: String
) -> Button:
    var button := Button.new()

    button.icon = Registry.get_icon(id)
    button.tooltip_text = description
    button.custom_minimum_size = Vector2(52, 52)

    button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    button.expand_icon = true

    button.add_theme_constant_override(
        "icon_max_width", 30
    )

    DesktopTheme.style_button(button)

    return button


func create_top_bar() -> void:
    var bar := Panel.new()

    root.add_child(bar)

    bar.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_WIDE
    )

    bar.offset_bottom = 38

    bar.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#101722"), 0
        )
    )

    var menu_button := make_top_bar_button(
        "launcher", "Aplicativos"
    )

    bar.add_child(menu_button)

    menu_button.position = Vector2(8, 1)
    menu_button.custom_minimum_size = Vector2(36, 36)

    menu_button.pressed.connect(toggle_launcher)

    clock_label = Label.new()

    bar.add_child(clock_label)

    clock_label.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    clock_label.offset_left = -100
    clock_label.offset_right = 100
    clock_label.offset_top = -18
    clock_label.offset_bottom = 18

    clock_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    clock_label.vertical_alignment = (
        VERTICAL_ALIGNMENT_CENTER
    )

    clock_label.add_theme_font_size_override(
        "font_size", 16
    )

    var status := HBoxContainer.new()

    bar.add_child(status)

    status.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    status.offset_left = -85
    status.offset_right = -8

    var wifi := TextureRect.new()

    wifi.texture = Registry.get_icon("wifi")
    wifi.custom_minimum_size = Vector2(24, 24)
    wifi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    wifi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    wifi.tooltip_text = "Rede simulada"

    status.add_child(wifi)

    var power := make_top_bar_button(
        "power", "Sair do computador"
    )

    power.custom_minimum_size = Vector2(36, 36)

    power.pressed.connect(close_desktop)

    status.add_child(power)


func create_dock() -> void:
    var center := CenterContainer.new()

    root.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_WIDE
    )

    center.offset_top = -88
    center.offset_bottom = -12
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var dock := PanelContainer.new()

    center.add_child(dock)

    dock.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#111a27"), 16
        )
    )

    var layout := HBoxContainer.new()

    dock.add_child(layout)

    layout.add_theme_constant_override(
        "separation", 6
    )

    var menu := make_icon_button(
        "launcher", "Aplicativos"
    )

    menu.pressed.connect(toggle_launcher)

    layout.add_child(menu)

    layout.add_child(VSeparator.new())

    for index in range(7):
        var app: Dictionary = Registry.APPLICATIONS[index]

        var button := make_icon_button(
            app["id"], app["name"]
        )

        button.pressed.connect(
            open_application.bind(app["name"])
        )

        layout.add_child(button)


func create_launcher() -> void:
    launcher = PanelContainer.new()

    root.add_child(launcher)

    launcher.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    launcher.offset_left = -270
    launcher.offset_right = 270
    launcher.offset_top = -210
    launcher.offset_bottom = 210

    launcher.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#17212f"), 16
        )
    )

    var layout := VBoxContainer.new()
    launcher.add_child(layout)

    layout.add_theme_constant_override(
        "separation", 12
    )

    var title := Label.new()
    title.text = "Aplicativos"

    title.add_theme_font_size_override(
        "font_size", 22
    )

    layout.add_child(title)

    var grid := GridContainer.new()
    grid.columns = 3

    grid.add_theme_constant_override(
        "h_separation", 10
    )

    grid.add_theme_constant_override(
        "v_separation", 10
    )

    layout.add_child(grid)

    for app in Registry.APPLICATIONS:
        var button := make_icon_button(
            app["id"], app["name"]
        )

        button.text = app["name"]

        button.custom_minimum_size = Vector2(160, 100)

        button.vertical_icon_alignment = (
            VERTICAL_ALIGNMENT_TOP
        )

        button.alignment = HORIZONTAL_ALIGNMENT_CENTER

        button.pressed.connect(
            open_application.bind(app["name"])
        )

        grid.add_child(button)

    launcher.hide()


func toggle_launcher() -> void:
    launcher.visible = not launcher.visible

    if launcher.visible:
        launcher.move_to_front()


func create_application_window() -> void:
    application_window = PanelContainer.new()

    root.add_child(application_window)

    application_window.position = Vector2(280, 150)
    application_window.size = Vector2(720, 420)

    application_window.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style()
    )

    var layout := VBoxContainer.new()

    application_window.add_child(layout)

    var titlebar := HBoxContainer.new()
    layout.add_child(titlebar)

    titlebar.gui_input.connect(on_titlebar_input)

    application_title = Label.new()

    application_title.mouse_filter = (
        Control.MOUSE_FILTER_PASS
    )

    application_title.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    application_title.add_theme_font_size_override(
        "font_size", 18
    )

    titlebar.add_child(application_title)

    var minimize := Button.new()
    minimize.text = "-"
    minimize.custom_minimum_size = Vector2(38, 32)
    minimize.pressed.connect(close_application)

    DesktopTheme.style_button(minimize)
    titlebar.add_child(minimize)

    var maximize := Button.new()
    maximize.text = "[]"
    maximize.custom_minimum_size = Vector2(38, 32)
    maximize.pressed.connect(toggle_maximize)

    DesktopTheme.style_button(maximize)
    titlebar.add_child(maximize)

    var close_button := Button.new()
    close_button.text = "X"
    close_button.custom_minimum_size = Vector2(38, 32)
    close_button.pressed.connect(close_application)

    DesktopTheme.style_button(close_button)
    titlebar.add_child(close_button)

    layout.add_child(HSeparator.new())

    application_content = Label.new()

    application_content.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    application_content.vertical_alignment = (
        VERTICAL_ALIGNMENT_CENTER
    )

    application_content.size_flags_vertical = (
        Control.SIZE_EXPAND_FILL
    )

    application_content.modulate = Color("#8294a6")

    application_host = VBoxContainer.new()

    application_host.size_flags_vertical = (
        Control.SIZE_EXPAND_FILL
    )

    layout.add_child(application_host)
    application_host.add_child(application_content)

    application_window.hide()


func on_titlebar_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            dragging = event.pressed and not maximized

    if event is InputEventMouseMotion and dragging:
        application_window.position += event.relative

        application_window.position.x = clampf(
            application_window.position.x,
            0.0,
            maxf(0.0, root.size.x - application_window.size.x)
        )

        application_window.position.y = clampf(
            application_window.position.y,
            38.0,
            maxf(38.0, root.size.y - 100.0
                - application_window.size.y)
        )


func toggle_maximize() -> void:
    if maximized:
        application_window.position = restore_rect.position
        application_window.size = restore_rect.size
        maximized = false
    else:
        restore_rect = Rect2(
            application_window.position,
            application_window.size
        )

        application_window.position = Vector2(12, 48)
        application_window.size = root.size - Vector2(24, 145)

        maximized = true

    dragging = false


func open_application(app: String) -> void:
    launcher.hide()

    application_title.text = app

    load_application_content(app)

    application_window.show()
    application_window.move_to_front()

    application_window.modulate.a = 0.0

    var tween := create_tween()

    tween.tween_property(
        application_window,
        "modulate:a",
        1.0,
        0.15
    )


func close_application() -> void:
    dragging = false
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
    launcher.hide()

    clock_label.text = atmosphere.get_world_time()

    root.show()

    print("[Computer] Desktop opened")


func close_desktop() -> void:
    if not desktop_open:
        return

    desktop_open = false

    close_application()
    launcher.hide()
    root.hide()

    player.set_controls_enabled(true)

    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    print("[Computer] Desktop closed")


func _input(event: InputEvent) -> void:
    if not desktop_open:
        return

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if not event.pressed:
                dragging = false

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_ESCAPE:
                if launcher.visible:
                    launcher.hide()
                elif application_window.visible:
                    close_application()
                else:
                    close_desktop()

                get_viewport().set_input_as_handled()


func on_wallpaper_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                launcher.hide()


func make_top_bar_button(
    id: String,
    description: String
) -> Button:
    var button := Button.new()

    button.icon = Registry.get_icon(id)
    button.tooltip_text = description

    button.custom_minimum_size = Vector2(36, 36)
    button.focus_mode = Control.FOCUS_NONE
    button.expand_icon = true

    button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

    button.add_theme_constant_override(
        "icon_max_width", 20
    )

    var normal := StyleBoxEmpty.new()

    button.add_theme_stylebox_override(
        "normal", normal
    )

    var hover := StyleBoxFlat.new()

    hover.bg_color = Color("#263548")
    hover.set_corner_radius_all(5)

    hover.content_margin_left = 4
    hover.content_margin_right = 4
    hover.content_margin_top = 4
    hover.content_margin_bottom = 4

    button.add_theme_stylebox_override(
        "hover", hover
    )

    button.add_theme_stylebox_override(
        "pressed", hover
    )

    return button


func load_application_content(app: String) -> void:
    if is_instance_valid(active_application):
        application_host.remove_child(active_application)
        active_application.queue_free()
        active_application = null

    application_content.hide()

    match app:
        "Contratos":
            var contracts = ContractsApp.new()

            application_host.add_child(contracts)
            contracts.initialize(mission_service.get_manager())

            active_application = contracts

        "Terminal":
            var terminal = TerminalApp.new()

            application_host.add_child(terminal)
            terminal.initialize(filesystem, atmosphere)

            active_application = terminal

        "Navegador":
            var browser = BrowserApp.new()

            application_host.add_child(browser)
            browser.initialize(filesystem)

            active_application = browser

        "Arquivos":
            var manager = FileManagerApp.new()

            application_host.add_child(manager)
            manager.initialize(filesystem)

            active_application = manager

        "Dispositivos":
            var devices = DevicesApp.new()

            application_host.add_child(devices)
            devices.initialize(device_manager)

            active_application = devices

        _:
            application_content.text = (
                app + "\n\nAplicativo em desenvolvimento."
            )

            application_content.show()


func _unhandled_key_input(_event: InputEvent) -> void:
    if desktop_open:
        get_viewport().set_input_as_handled()
