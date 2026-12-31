extends CanvasLayer

const USBFlashDrive = preload(
    "res://scripts/electronics/storage/usb_flash_drive.gd"
)

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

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

const MessagesApp = preload(
    "res://scripts/computer/applications/messages.gd"
)

const SecurityApp = preload(
    "res://scripts/computer/applications/security.gd"
)

const ContractOfferPopup = preload(
    "res://scripts/computer/contract_offer_popup.gd"
)

const FinanceApp = preload(
    "res://scripts/computer/applications/finance.gd"
)

@onready var finance_service = $"../FinanceService"

var offer_popup: ContractOfferPopup
var messages_button: Button
var messages_highlight: Panel
var messages_highlight_tween: Tween
var power_button: Button
var power_highlight: Panel
var power_highlight_tween: Tween

var device_manager = DeviceManager.new()

const WebRuntime = preload(
    "res://scripts/network/web/web_runtime.gd"
)

var web_runtime := WebRuntime.new()

var filesystem = VirtualFilesystem.new()
var application_host: VBoxContainer
var active_application: Control

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var dock_highlights: Dictionary = {}

var brute_guidance_address: String = ""
var authentication_guidance_active: bool = false
var brute_launcher_highlight: Panel
var brute_app_highlight: Panel

var desktop_open: bool = false

var root: Control
var clock_label: Label
var launcher: PanelContainer

const NotepadApp = preload("res://scripts/computer/applications/notepad.gd")
var notepad_window: NotepadApp
var notepad_task: Button

var application_window: PanelContainer
var application_title: Label
var application_content: Label

var dragging: bool = false
var maximized: bool = false
var restore_rect: Rect2

@onready var tutorial_service = $"../TutorialService"
@onready var player = $"../Player"
@onready var inventory = $"../PlayerInventory"
@onready var atmosphere = $"../Atmosphere"
@onready var mission_service = $"../MissionService"


func _ready() -> void:
    add_to_group("computer_desktop")

    if not web_runtime.initialize():
        push_error("[Web] Runtime initialization failed.")

    device_manager.register_device(
        ESP32.new("drone-001", "ESP32 - Drone")
    )

    device_manager.register_device(
        ESP32.new("board-001", "ESP32 - DevKit")
    )

    device_manager.set_connection_guard(
        "drone-001",
        is_drone_available
    )

    device_manager.set_connection_guard(
        "board-001",
        is_esp32_available
    )

    inventory.inventory_changed.connect(
        synchronize_drone_connection
    )

    device_manager.set_connection_guard(
        USBData.DEVICE_ID,
        is_mission_usb_available
    )

    inventory.inventory_changed.connect(
        synchronize_mission_usb_connection
    )

    synchronize_mission_usb_connection()


    create_desktop()

    tutorial_service.step_changed.connect(
        on_tutorial_step_changed
    )

    root.hide()

    print("[Computer] Desktop initialized")


func _process(_delta: float) -> void:
    if desktop_open:
        clock_label.text = atmosphere.get_world_time()

    update_dock_highlights()
    update_brute_guidance()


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
    create_offer_popup()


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

    status.offset_left = -125
    status.offset_right = -8

    var wifi := TextureRect.new()

    wifi.texture = Registry.get_icon("wifi")
    wifi.custom_minimum_size = Vector2(24, 24)
    wifi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    wifi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    wifi.tooltip_text = "Rede simulada"

    messages_button = make_top_bar_button(
        "messages", "Mensagens"
    )

    messages_button.pressed.connect(
        open_application.bind("Mensagens")
    )

    status.add_child(messages_button)

    status.add_child(wifi)

    var power := make_top_bar_button(
        "power", "Sair do computador"
    )

    power.custom_minimum_size = Vector2(36, 36)

    power.pressed.connect(close_desktop)

    status.add_child(power)

    power_button = power
    create_power_highlight()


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

    brute_launcher_highlight = TutorialHighlight.new()
    brute_launcher_highlight.attach_to(menu)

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

        if app["name"] in [
            "Dispositivos",
            "Contratos",
            "Finanças"
        ]:
            var highlight = TutorialHighlight.new()
            highlight.attach_to(button)

            dock_highlights[app["name"]] = highlight

    notepad_task = Button.new()
    notepad_task.text = "Bloco de Notas"
    notepad_task.tooltip_text = "Restaurar ou minimizar o Bloco de Notas"
    notepad_task.custom_minimum_size = Vector2(110, 52)
    DesktopTheme.style_button(notepad_task)
    notepad_task.pressed.connect(toggle_notepad_task)
    layout.add_child(notepad_task)
    notepad_task.hide()


func create_launcher() -> void:
    launcher = PanelContainer.new()

    root.add_child(launcher)

    launcher.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )

    launcher.offset_left = -360
    launcher.offset_right = 360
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
    grid.columns = 4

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

        if app["id"] == "brute":
            brute_app_highlight = TutorialHighlight.new()
            brute_app_highlight.attach_to(button)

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

    # Resize only the financial app, on layout/window events.
    root.resized.connect(fit_finance_window, CONNECT_DEFERRED)
    application_window.minimum_size_changed.connect(fit_finance_window, CONNECT_DEFERRED)


func fit_finance_window() -> void:
    if not is_instance_valid(active_application) or not application_window.is_visible_in_tree():
        return
    if not active_application is FinanceApp:
        return

    # Keep the window between the top bar and dock, with small side margins.
    var origin := Vector2(12, 48)
    var available := (root.size - Vector2(24, 145)).max(Vector2.ZERO)
    var minimum := application_window.get_combined_minimum_size()
    var requested := available if maximized else application_window.size.min(available)
    var target := requested.max(minimum)
    var position := origin if maximized else application_window.position.clamp(
        origin, (origin + available - target).max(origin)
    )
    if application_window.size != target:
        application_window.size = target
    if application_window.position != position:
        application_window.position = position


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
        fit_finance_window()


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
    fit_finance_window.call_deferred()


func open_application(app: String) -> void:
    launcher.hide()

    application_title.text = app

    load_application_content(app)

    application_window.show()
    application_window.move_to_front()
    fit_finance_window.call_deferred()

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

    tutorial_service.on_computer_opened()

    offer_popup.set_desktop_active(true)

    update_power_highlight()

    print("[Computer] Desktop opened")


func close_desktop() -> void:
    if not desktop_open:
        return

    desktop_open = false

    close_application()
    launcher.hide()
    offer_popup.set_desktop_active(false)
    root.hide()

    player.set_controls_enabled(true)

    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    tutorial_service.on_computer_closed()

    update_power_highlight()

    print("[Computer] Desktop closed")


func _input(event: InputEvent) -> void:
    if not desktop_open:
        return

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if not event.pressed:
                dragging = false
                if is_instance_valid(notepad_window):
                    notepad_window.dragging = false
            elif not launcher.visible:
                focus_desktop_window(event.position)

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.ctrl_pressed and event.physical_keycode == KEY_S and not launcher.visible and notepad_is_front():
                notepad_window.save_document()
                get_viewport().set_input_as_handled()
                return
            if event.physical_keycode == KEY_ESCAPE:
                if launcher.visible:
                    launcher.hide()
                elif notepad_is_front():
                    notepad_window.request_close()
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


const BruteApp = preload(
    "res://scripts/computer/applications/brute.gd"
)


func load_application_content(app: String) -> void:
    if is_instance_valid(active_application):
        application_host.remove_child(active_application)
        active_application.queue_free()
        active_application = null

    application_content.hide()

    match app:
        "Segurança":
            var security_app = SecurityApp.new()

            application_host.add_child(security_app)

            security_app.initialize(
                mission_service.computer_security,
                mission_service.get_manager(),
                mission_service.mission_03_event_id,
                filesystem
            )

            active_application = security_app

        "Mensagens":
            tutorial_service.on_messages_opened()

            var messages = MessagesApp.new()

            application_host.add_child(messages)
            messages.initialize(
                mission_service.get_inbox(),
                mission_service.get_message_service()
            )

            messages.virtual_link_requested.connect(
                open_virtual_address,
                CONNECT_DEFERRED
            )

            active_application = messages

            if authentication_guidance_active:
                messages.configure_authentication_guidance()

        "Contratos":
            var contracts = ContractsApp.new()

            application_host.add_child(contracts)
            contracts.initialize(mission_service.get_manager())

            active_application = contracts

        "Finanças":
            var finance = FinanceApp.new()

            application_host.add_child(finance)
            finance.initialize(finance_service)

            active_application = finance
            finance.tabs.tab_changed.connect(
                func(_index: int) -> void: fit_finance_window.call_deferred()
            )

        "Terminal":
            var terminal = TerminalApp.new()

            application_host.add_child(terminal)
            terminal.initialize(filesystem, atmosphere)

            active_application = terminal

        "Brute":
            var brute = BruteApp.new()

            application_host.add_child(brute)
            brute.initialize(web_runtime)

            if not brute_guidance_address.is_empty():
                if mission_service.has_security_incident():
                    brute.configure_guidance(
                        brute_guidance_address
                    )

                    brute.guidance_completed.connect(
                        complete_brute_guidance
                    )

            active_application = brute

        "Navegador":
            var browser = BrowserApp.new()

            application_host.add_child(browser)
            browser.initialize(filesystem, web_runtime)

            active_application = browser

        "Arquivos":
            var manager = FileManagerApp.new()

            application_host.add_child(manager)
            manager.initialize(filesystem)

            manager.text_file_requested.connect(open_notepad)
            active_application = manager

        "Dispositivos":
            var devices = DevicesApp.new()

            application_host.add_child(devices)
            devices.initialize(
                device_manager,
                filesystem,
                mission_service,
                hacking_service
            )

            active_application = devices

        _:
            application_content.text = (
                app + "\n\nAplicativo em desenvolvimento."
            )

            application_content.show()


func _unhandled_key_input(_event: InputEvent) -> void:
    if desktop_open:
        get_viewport().set_input_as_handled()


func create_offer_popup() -> void:
    offer_popup = ContractOfferPopup.new()

    root.add_child(offer_popup)

    offer_popup.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    offer_popup.offset_left = -390
    offer_popup.offset_right = -20
    offer_popup.offset_top = 52
    offer_popup.offset_bottom = 52

    offer_popup.initialize(
        mission_service.get_inbox()
    )

    offer_popup.visibility_changed.connect(
        on_offer_visibility_changed
    )

    mission_service.get_inbox().changed.connect(
        update_message_indicator
    )

    mission_service.get_message_service().changed.connect(
        update_message_indicator
    )

    mission_service.get_inbox().offer_accepted.connect(
        on_tutorial_contract_accepted
    )

    update_message_indicator()


func update_message_indicator() -> void:
    var count: int = (
        mission_service.get_inbox().get_pending_count()
        + mission_service.get_message_service().get_unread_count()
    )

    messages_button.tooltip_text = (
        "Mensagens: %d pendente(s)" % count
    )

    if count > 0:
        messages_button.modulate = Color("#8bbdf1")
    else:
        messages_button.modulate = Color.WHITE

    update_messages_highlight()


@onready var drone = $"../Drone"
@onready var hacking_service = $"../HackingService"


func is_drone_available() -> bool:
    return (
        inventory.has_drone()
        and inventory.stored_drone == drone
        and drone.is_stored()
    )


func synchronize_drone_connection() -> void:
    if not is_drone_available():
        device_manager.disconnect_device("drone-001")

    device_manager.changed.emit()


func on_tutorial_contract_accepted(
    _mission_id: String
) -> void:
    tutorial_service.on_contract_accepted()



func on_offer_visibility_changed() -> void:
    var popup_visible: bool = (
        desktop_open
        and offer_popup.is_visible_in_tree()
    )

    tutorial_service.on_offer_visibility_changed(
        popup_visible
    )

    var highlight: bool = (
        popup_visible
        and tutorial_service.get_guidance_step()
            == tutorial_service.Step.REVIEW_CONTRACT
    )

    offer_popup.set_tutorial_highlight(highlight)



func create_power_highlight() -> void:
    power_highlight = Panel.new()

    power_button.add_child(power_highlight)

    power_highlight.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    power_highlight.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    power_highlight.offset_left = 1
    power_highlight.offset_top = 1
    power_highlight.offset_right = -1
    power_highlight.offset_bottom = -1

    var style := StyleBoxFlat.new()

    style.bg_color = Color.TRANSPARENT
    style.border_color = Color("#7fffd0")

    style.set_border_width_all(2)
    style.set_corner_radius_all(24)

    power_highlight.add_theme_stylebox_override(
        "panel", style
    )

    power_highlight.hide()


func on_tutorial_step_changed(_step: int) -> void:
    update_power_highlight()
    if tutorial_service.is_mission_guidance_hidden():
        offer_popup.set_tutorial_highlight(false)


func update_power_highlight() -> void:
    update_messages_highlight()

    if not is_instance_valid(power_highlight):
        return

    var enabled: bool = (
        desktop_open
        and tutorial_service.get_guidance_step()
            == tutorial_service.Step.EXIT_COMPUTER
    )

    if power_highlight_tween != null:
        if power_highlight_tween.is_valid():
            power_highlight_tween.kill()

    power_highlight_tween = null

    power_highlight.visible = enabled

    if not enabled:
        return

    power_highlight.modulate.a = 1.0

    power_highlight_tween = create_tween()
    power_highlight_tween.set_loops()

    power_highlight_tween.tween_property(
        power_highlight,
        "modulate:a",
        0.35,
        0.8
    )

    power_highlight_tween.tween_property(
        power_highlight,
        "modulate:a",
        1.0,
        0.8
    )



func create_messages_highlight() -> void:
    messages_highlight = Panel.new()
    messages_button.add_child(messages_highlight)

    messages_highlight.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    messages_highlight.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    messages_highlight.offset_left = 1
    messages_highlight.offset_top = 1
    messages_highlight.offset_right = -1
    messages_highlight.offset_bottom = -1

    var style := StyleBoxFlat.new()

    style.bg_color = Color.TRANSPARENT
    style.border_color = Color("#7fffd0")

    style.set_border_width_all(2)
    style.set_corner_radius_all(24)

    messages_highlight.add_theme_stylebox_override(
        "panel", style
    )

    messages_highlight.hide()


func update_messages_highlight() -> void:
    if not is_instance_valid(messages_button):
        return

    if not is_instance_valid(messages_highlight):
        create_messages_highlight()

    var has_unread_messages: bool = (
        mission_service.get_message_service().get_unread_count() > 0
    )

    var tutorial_requires_messages: bool = (
        not mission_service.has_security_incident()
        and tutorial_service.get_guidance_step()
            == tutorial_service.Step.CHECK_MESSAGES
    )

    var enabled: bool = (
        desktop_open
        and (
            has_unread_messages
            or tutorial_requires_messages
        )
    )

    if authentication_guidance_active:
        if desktop_open and mission_service.has_security_incident():
            enabled = (
                not application_window.visible
                or application_title.text != "Mensagens"
            )

    if messages_highlight.visible == enabled:
        return

    if messages_highlight_tween != null:
        if messages_highlight_tween.is_valid():
            messages_highlight_tween.kill()

    messages_highlight_tween = null
    messages_highlight.visible = enabled

    if not enabled:
        return

    messages_highlight.modulate.a = 1.0

    messages_highlight_tween = create_tween()
    messages_highlight_tween.set_loops()

    messages_highlight_tween.set_trans(Tween.TRANS_SINE)
    messages_highlight_tween.set_ease(Tween.EASE_IN_OUT)

    messages_highlight_tween.tween_property(
        messages_highlight,
        "modulate:a",
        0.35,
        0.8
    )

    messages_highlight_tween.tween_property(
        messages_highlight,
        "modulate:a",
        1.0,
        0.8
    )


func update_dock_highlights() -> void:
    var target: String = ""

    if desktop_open:
        var step: int = tutorial_service.get_guidance_step()

        if step in [
            tutorial_service.Step.OPEN_DEVICES,
            tutorial_service.Step.CONNECT_DRONE,
            tutorial_service.Step.TRANSFER_CAPTURE
        ]:
            target = "Dispositivos"

        elif step in [
            tutorial_service.Step.OPEN_CONTRACTS,
            tutorial_service.Step.SUBMIT_CONTRACT
        ]:
            target = "Contratos"

        elif not tutorial_service.is_mission_guidance_hidden() and tutorial_service.is_financial_step():
            target = "Finanças"

        var second_step: int = (
            tutorial_service.get_mission_02_step()
        )

        var second_steps = (
            tutorial_service.Mission02Tutorial.Step
        )

        if second_step == second_steps.OPEN_DEVICES:
            target = "Dispositivos"

        elif second_step == second_steps.OPEN_CONTRACTS:
            target = "Contratos"

        if application_window.visible:
            if application_title.text == target:
                target = ""

    for app_name in dock_highlights:
        var highlight = dock_highlights[app_name]

        if is_instance_valid(highlight):
            highlight.set_active(app_name == target)


func open_virtual_address(address: String) -> void:
    if not desktop_open:
        return

    if not web_runtime.registry.has_server(address):
        return

    open_application("Navegador")

    if is_instance_valid(active_application):
        active_application.navigate(address)

    if mission_service.has_security_incident():
        var normalized: String = (
            web_runtime.registry.normalize_address(address)
        )

        if normalized == "10.20.0.10":
            if not web_runtime.authentication.is_authenticated(
                "cctv-server-001"
            ):
                if not authentication_guidance_active:
                    brute_guidance_address = normalized
                update_brute_guidance()

    print("[Computer] Virtual address opened: ", address)


func update_brute_guidance() -> void:
    var enabled: bool = (
        desktop_open
        and not brute_guidance_address.is_empty()
        and mission_service.has_security_incident()
    )

    var brute_visible: bool = (
        is_instance_valid(application_window)
        and application_window.visible
        and application_title.text == "Brute"
    )

    var launcher_visible: bool = (
        is_instance_valid(launcher)
        and launcher.visible
    )

    if is_instance_valid(brute_launcher_highlight):
        brute_launcher_highlight.set_active(
            enabled
            and not launcher_visible
            and not brute_visible
        )

    if is_instance_valid(brute_app_highlight):
        brute_app_highlight.set_active(
            enabled and launcher_visible
        )


func complete_brute_guidance() -> void:
    authentication_guidance_active = true
    brute_guidance_address = ""

    update_messages_highlight()
    update_brute_guidance()

    print("[Tutorial] Brute guidance completed.")


func is_authentication_guidance_active() -> bool:
    return (
        authentication_guidance_active
        and mission_service.has_security_incident()
    )


func complete_authentication_guidance() -> void:
    authentication_guidance_active = false
    brute_guidance_address = ""

    update_messages_highlight()
    update_brute_guidance()

    print("[Tutorial] Authentication guidance completed.")


func get_incident_tutorial_instruction() -> Dictionary:
    if not desktop_open:
        return {}

    if not mission_service.has_security_incident():
        return {}

    if (
        is_instance_valid(active_application)
        and application_window.visible
        and application_title.text == "Brute"
    ):
        if active_application.is_waiting_for_password_copy():
            return {
                "title": "Senha encontrada",
                "description": (
                    "Desça até o final do aplicativo Brute "
                    + "e copie a senha que encontramos."
                )
            }

    if authentication_guidance_active:
        if (
            not application_window.visible
            or application_title.text == "Brute"
        ):
            return {
                "title": "Senha copiada",
                "description": (
                    "Abra novamente as mensagens clicando "
                    + "no ícone que está pulsando no canto "
                    + "superior direito da tela."
                )
            }

        if application_title.text == "Mensagens":
            return {
                "title": "Acesse o servidor",
                "description": (
                    "Abra a mensagem do contratante "
                    + "e clique no endereço do servidor."
                )
            }

        if application_title.text == "Navegador":
            return {
                "title": "Autenticação",
                "description": (
                    "Informe o usuário recebido na mensagem "
                    + "e cole a senha encontrada pelo Brute."
                )
            }

    return {}


func is_mission_usb_available() -> bool:
    return inventory.has_mission_item(USBData.ITEM_ID)


func synchronize_mission_usb_connection() -> void:
    var device = device_manager.get_device(
        USBData.DEVICE_ID
    )

    if is_mission_usb_available():
        if device == null:
            device_manager.register_device(
                USBFlashDrive.new()
            )

        return

    if device == null:
        return

    if device.connected:
        device_manager.disconnect_device(
            USBData.DEVICE_ID
        )

    device_manager.unregister_device(
        USBData.DEVICE_ID
    )


func is_esp32_available() -> bool:
    return inventory.has_equipment("board-001")


func open_notepad(path: String) -> void:
    if not filesystem.is_file(path) or filesystem.is_protected_file(path):
        return
    if not is_instance_valid(notepad_window):
        notepad_window = NotepadApp.new()
        root.add_child(notepad_window)
        notepad_window.initialize(filesystem, root)
        notepad_window.document_closed.connect(notepad_task.hide)
    launcher.hide()
    notepad_window.open_document(path)
    if notepad_window.has_document():
        notepad_task.show()


func notepad_is_front() -> bool:
    return is_instance_valid(notepad_window) and notepad_window.visible and (
        not application_window.visible or notepad_window.get_index() > application_window.get_index()
    )


func toggle_notepad_task() -> void:
    if not is_instance_valid(notepad_window) or not notepad_window.has_document():
        return
    launcher.hide()
    if notepad_is_front():
        notepad_window.minimize_window()
    else:
        notepad_window.restore_window()


func focus_desktop_window(point: Vector2) -> void:
    if not is_instance_valid(notepad_window) or not notepad_window.visible:
        return
    var hits_note := notepad_window.get_global_rect().has_point(point)
    var hits_app := application_window.visible and application_window.get_global_rect().has_point(point)
    if hits_note and (not hits_app or notepad_is_front()):
        notepad_window.move_to_front()
    elif hits_app:
        application_window.move_to_front()
