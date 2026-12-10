extends RefCounted

const Notification = preload(
    "res://scripts/notifications/notification.gd"
)

signal changed
signal notification_added(notification_id: String)
signal notification_started(notification_id: String)
signal notification_finished(notification_id: String)

const MAX_QUEUE: int = 32
const MAX_HISTORY: int = 100

var _queue: Array[Notification] = []
var _history: Array[Dictionary] = []

var _active: Notification
var _remaining: float = 0.0


func contains(id: String) -> bool:
    if _active != null:
        if _active.notification_id == id:
            return true

    for notification in _queue:
        if notification.notification_id == id:
            return true

    return false


func publish(notification: Notification) -> bool:
    if notification == null:
        return false

    if not notification.is_valid():
        return false

    if contains(notification.notification_id):
        return false

    if _queue.size() >= MAX_QUEUE:
        return false

    var snapshot := Notification.new(
        notification.notification_id,
        notification.title,
        notification.message,
        notification.category,
        notification.priority,
        notification.duration
    )

    snapshot.created_at = notification.created_at

    var index := _queue.size()

    for i in range(_queue.size()):
        if snapshot.priority > _queue[i].priority:
            index = i
            break

    _queue.insert(index, snapshot)

    notification_added.emit(snapshot.notification_id)

    changed.emit()

    return true


func get_pending_count() -> int:
    return _queue.size()


func has_active_notification() -> bool:
    return _active != null


func get_active_notification() -> Dictionary:
    if _active == null:
        return {}

    return _active.get_information()


func get_remaining_time() -> float:
    return _remaining


func get_remaining_ratio() -> float:
    if _active == null:
        return 0.0

    return clampf(
        _remaining / _active.duration,
        0.0,
        1.0
    )


func start_next() -> bool:
    if _active != null:
        return false

    if _queue.is_empty():
        return false

    _active = _queue.pop_front()
    _remaining = _active.duration

    notification_started.emit(
        _active.notification_id
    )

    changed.emit()

    return true


func dismiss_active() -> bool:
    if _active == null:
        return false

    var id := _active.notification_id

    _history.append(
        _active.get_information()
    )

    while _history.size() > MAX_HISTORY:
        _history.pop_front()

    _active = null
    _remaining = 0.0

    notification_finished.emit(id)

    changed.emit()

    return true


func update(delta: float) -> void:
    if not is_finite(delta) or delta <= 0.0:
        return

    if _active == null:
        start_next()
        return

    _remaining = maxf(
        0.0,
        _remaining - delta
    )

    if _remaining <= 0.0:
        dismiss_active()


func get_history() -> Array[Dictionary]:
    return _history.duplicate(true)


func clear_history() -> void:
    _history.clear()
    changed.emit()
