extends RefCounted

enum Category {
    SYSTEM,
    CONTRACT,
    RECORDING,
    NETWORK,
    EQUIPMENT,
    FINANCE,
    MESSAGE,
    SECURITY
}

enum Priority {
    LOW,
    NORMAL,
    HIGH,
    CRITICAL
}

var notification_id: String
var title: String
var message: String
var category: Category
var priority: Priority
var duration: float
var created_at: int


func _init(
    id: String,
    notification_title: String,
    notification_message: String,
    notification_category: Category = Category.SYSTEM,
    notification_priority: Priority = Priority.NORMAL,
    display_duration: float = 5.0
) -> void:
    notification_id = id.strip_edges()
    title = notification_title
    message = notification_message
    category = notification_category
    priority = notification_priority

    if not is_finite(display_duration):
        display_duration = 5.0

    duration = clampf(display_duration, 1.0, 30.0)
    created_at = Time.get_ticks_msec()


func is_valid() -> bool:
    return (
        not notification_id.is_empty()
        and not title.strip_edges().is_empty()
        and not message.strip_edges().is_empty()
    )


func get_information() -> Dictionary:
    return {
        "id": notification_id,
        "title": title,
        "message": message,
        "category": category,
        "priority": priority,
        "duration": duration,
        "created_at": created_at
    }
