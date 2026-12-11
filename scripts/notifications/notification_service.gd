extends Node

const Notification = preload(
    "res://scripts/notifications/notification.gd"
)

const NotificationManager = preload(
    "res://scripts/notifications/notification_manager.gd"
)

var manager := NotificationManager.new()


func _ready() -> void:
    print("[Notifications] Notification service initialized")


func _process(delta: float) -> void:
    manager.update(delta)


func get_manager() -> NotificationManager:
    return manager


func publish(
    id: String,
    title: String,
    message: String,
    category: Notification.Category = Notification.Category.SYSTEM,
    priority: Notification.Priority = Notification.Priority.NORMAL,
    duration: float = 5.0
) -> bool:
    return manager.publish(
        Notification.new(
            id,
            title,
            message,
            category,
            priority,
            duration
        )
    )
