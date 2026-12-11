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

var animation: Tween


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

    root.add_child(panel)

    panel.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    panel.offset_left = -364
    panel.offset_right = -24
    panel.offset_top = 56
    panel.offset_bottom = 56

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


func on_notification_finished(_id: String) -> void:
    stop_animation()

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
