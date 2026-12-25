extends CanvasLayer

const Notification = preload(
    "res://scripts/notifications/notification.gd"
)

const NotificationManager = preload(
    "res://scripts/notifications/notification_manager.gd"
)

var manager: NotificationManager

var root: Control
var panel: PanelContainer

var category_label: Label
var title_label: Label
var message_label: Label
var progress_bar: ProgressBar

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var analyze_button: Button
var analyze_highlight: TutorialHighlight

var animation: Tween
var notification_column: VBoxContainer
var notification_spacer: Control


func _ready() -> void:
    var service = $"../NotificationService"
    initialize(service.get_manager())


func initialize(
    notification_manager: NotificationManager
) -> void:
    manager = notification_manager

    layer = 10

    create_interface()

    manager.notification_started.connect(
        on_notification_started
    )

    manager.notification_finished.connect(
        on_notification_finished
    )

    if manager.has_active_notification():
        on_notification_started("")


func create_interface() -> void:
    root = Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    panel = PanelContainer.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var margins := MarginContainer.new()
    margins.mouse_filter = Control.MOUSE_FILTER_IGNORE

    root.add_child(margins)

    margins.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    margins.add_theme_constant_override("margin_left", 24)
    margins.add_theme_constant_override("margin_right", 24)
    margins.add_theme_constant_override("margin_top", 56)
    margins.add_theme_constant_override("margin_bottom", 24)

    notification_column = VBoxContainer.new()
    notification_column.mouse_filter = Control.MOUSE_FILTER_IGNORE

    notification_column.add_theme_constant_override(
        "separation", 0
    )

    margins.add_child(notification_column)

    panel.custom_minimum_size.x = 340

    panel.size_flags_horizontal = Control.SIZE_SHRINK_END
    panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

    notification_column.add_child(panel)

    notification_spacer = Control.new()
    notification_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    notification_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL

    notification_column.add_child(notification_spacer)

    var style := StyleBoxFlat.new()

    style.bg_color = Color("#202d3b")
    style.border_color = Color("#405366")

    style.set_border_width_all(1)
    style.set_corner_radius_all(8)

    style.content_margin_left = 16
    style.content_margin_right = 16
    style.content_margin_top = 14
    style.content_margin_bottom = 14

    panel.add_theme_stylebox_override(
        "panel", style
    )

    var layout := VBoxContainer.new()

    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_theme_constant_override("separation", 8)

    panel.add_child(layout)

    category_label = Label.new()
    category_label.add_theme_font_size_override(
        "font_size", 12
    )

    layout.add_child(category_label)

    title_label = Label.new()

    title_label.add_theme_font_size_override(
        "font_size", 19
    )

    title_label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    layout.add_child(title_label)

    message_label = Label.new()

    message_label.add_theme_font_size_override(
        "font_size", 14
    )

    message_label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    message_label.modulate = Color("#c3d0dd")

    layout.add_child(message_label)

    progress_bar = ProgressBar.new()

    progress_bar.max_value = 1.0
    progress_bar.step = 0.0
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size.y = 4
    progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var background := StyleBoxFlat.new()
    background.bg_color = Color("#344354")

    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("#8bbdf1")

    progress_bar.add_theme_stylebox_override(
        "background", background
    )

    progress_bar.add_theme_stylebox_override(
        "fill", fill
    )

    layout.add_child(progress_bar)

    analyze_button = Button.new()
    analyze_button.text = "Iniciar análise profunda"
    analyze_button.custom_minimum_size.y = 40
    analyze_button.mouse_filter = Control.MOUSE_FILTER_STOP

    var button_style := StyleBoxFlat.new()
    button_style.bg_color = Color("#24483e")
    button_style.border_color = Color("#73dba9")
    button_style.set_border_width_all(1)
    button_style.set_corner_radius_all(6)

    analyze_button.add_theme_stylebox_override(
        "normal", button_style
    )

    var hover_style := button_style.duplicate() as StyleBoxFlat
    hover_style.bg_color = Color("#326454")

    analyze_button.add_theme_stylebox_override(
        "hover", hover_style
    )

    analyze_button.add_theme_color_override(
        "font_color", Color("#d0f8e5")
    )

    layout.add_child(analyze_button)

    analyze_button.pressed.connect(
        on_analyze_threat_pressed
    )

    analyze_highlight = TutorialHighlight.new()
    analyze_highlight.attach_to(analyze_button)

    analyze_button.hide()

    panel.hide()


func get_category_label(category: int) -> String:
    match category:
        Notification.Category.CONTRACT:
            return "CONTRATOS"

        Notification.Category.RECORDING:
            return "GRAVAÇÃO"

        Notification.Category.NETWORK:
            return "REDE"

        Notification.Category.EQUIPMENT:
            return "EQUIPAMENTOS"

        Notification.Category.FINANCE:
            return "FINANÇAS"

        Notification.Category.MESSAGE:
            return "MENSAGENS"

        Notification.Category.SECURITY:
            return "SEGURANÇA"

        _:
            return "SISTEMA"


func get_priority_color(priority: int) -> Color:
    match priority:
        Notification.Priority.CRITICAL:
            return Color("#f07878")

        Notification.Priority.HIGH:
            return Color("#e5bd73")

        Notification.Priority.LOW:
            return Color("#8294a6")

        _:
            return Color("#8bbdf1")


func stop_animation() -> void:
    if animation != null and animation.is_valid():
        animation.kill()


func on_notification_started(_id: String) -> void:
    var information := manager.get_active_notification()

    if information.is_empty():
        return

    stop_animation()

    category_label.text = get_category_label(
        information["category"]
    )

    category_label.modulate = get_priority_color(
        information["priority"]
    )

    title_label.text = information["title"]
    message_label.text = information["message"]

    var security_alert: bool = (
        information["category"] == Notification.Category.SECURITY
    )

    notification_column.move_child(
        notification_spacer,
        0 if security_alert else 1
    )

    analyze_button.visible = security_alert
    analyze_button.disabled = not security_alert
    analyze_highlight.set_active(security_alert)


    progress_bar.value = manager.get_remaining_ratio()

    panel.modulate.a = 0.0
    panel.show()

    animation = create_tween()

    animation.tween_property(
        panel,
        "modulate:a",
        1.0,
        0.25
    )

    if not can_analyze_notification(information):
        analyze_highlight.set_active(false)
        analyze_button.hide()


func on_notification_finished(_id: String) -> void:
    stop_animation()

    analyze_button.disabled = true
    analyze_highlight.set_active(false)


    animation = create_tween()

    animation.tween_property(
        panel,
        "modulate:a",
        0.0,
        0.25
    )

    animation.tween_callback(panel.hide)


func _process(_delta: float) -> void:
    if manager == null:
        return

    if manager.has_active_notification():
        progress_bar.value = manager.get_remaining_ratio()


func on_analyze_threat_pressed() -> void:
    if not can_analyze_notification(
        manager.get_active_notification()
    ):
        return

    var information := manager.get_active_notification()

    if information.is_empty():
        return

    if information["category"] != Notification.Category.SECURITY:
        return

    var desktop = get_node_or_null("../ComputerDesktop")

    if not is_instance_valid(desktop):
        return

    if not desktop.desktop_open:
        return

    analyze_highlight.set_active(false)

    var mission_service = get_node_or_null(
        "../MissionService"
    )

    if is_instance_valid(mission_service):
        if not mission_service.start_mission_03(
            str(information["id"])
        ):
            print("[Mission03] Investigation cannot start yet.")

    desktop.open_application("Segurança")

    manager.dismiss_active()

    print("[Security] Player opened threat analysis.")


func can_analyze_notification(
    information: Dictionary
) -> bool:
    if information.get("category", -1) != Notification.Category.SECURITY:
        return false

    var event_id := str(information.get("id", ""))

    if event_id not in [
        "mission-02:unknown-threat",
        "debug:security-threat"
    ]:
        return false

    var mission_service = get_node_or_null(
        "../MissionService"
    )

    if not is_instance_valid(mission_service):
        return false

    var event: Dictionary = (
        mission_service.computer_security.get_event(event_id)
    )

    return (
        event.get("status", "") == "blocked"
        and event.get("analysis", "") == "not_started"
        and not event.get("quarantined", false)
    )
