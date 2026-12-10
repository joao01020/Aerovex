extends SceneTree

const Notification = preload(
    "res://scripts/notifications/notification.gd"
)

const NotificationManager = preload(
    "res://scripts/notifications/notification_manager.gd"
)

var passed: int = 0
var total: int = 0

var started_count: int = 0
var finished_count: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func create_notification(
    id: String,
    priority: Notification.Priority = Notification.Priority.NORMAL
) -> Notification:
    return Notification.new(
        id,
        "Notificação de teste",
        "Mensagem de teste.",
        Notification.Category.SYSTEM,
        priority,
        5.0
    )


func on_started(_id: String) -> void:
    started_count += 1


func on_finished(_id: String) -> void:
    finished_count += 1


func _initialize() -> void:
    var manager := NotificationManager.new()

    manager.notification_started.connect(on_started)
    manager.notification_finished.connect(on_finished)

    check(
        manager.get_pending_count() == 0,
        "Initial queue"
    )

    check(
        not manager.has_active_notification(),
        "Initial active state"
    )

    check(
        manager.get_history().is_empty(),
        "Initial history"
    )

    check(
        not manager.publish(null),
        "Reject null notification"
    )

    check(
        not manager.publish(create_notification("")),
        "Reject empty identifier"
    )

    var invalid := Notification.new(
        "invalid", "", "Mensagem"
    )

    check(
        not manager.publish(invalid),
        "Reject empty title"
    )

    var normal := create_notification("normal")

    check(
        normal.is_valid(),
        "Valid notification"
    )

    check(
        normal.duration == 5.0,
        "Default display duration"
    )

    check(
        manager.publish(normal),
        "Publish normal notification"
    )

    check(
        not manager.publish(normal),
        "Reject queued duplicate"
    )

    check(
        manager.publish(
            create_notification(
                "critical",
                Notification.Priority.CRITICAL
            )
        ),
        "Publish critical notification"
    )

    check(
        manager.publish(
            create_notification(
                "low",
                Notification.Priority.LOW
            )
        ),
        "Publish low priority notification"
    )

    check(
        manager.get_pending_count() == 3,
        "Pending notification count"
    )

    check(
        manager.start_next(),
        "Start next notification"
    )

    check(
        manager.get_active_notification()["id"] == "critical",
        "Critical priority ordering"
    )

    check(
        started_count == 1,
        "Notification started event"
    )

    check(
        not manager.start_next(),
        "Protect active notification"
    )

    check(
        not manager.publish(
            create_notification("critical")
        ),
        "Reject active duplicate"
    )

    manager.update(2.0)

    check(
        manager.get_remaining_time() == 3.0,
        "Notification countdown"
    )

    check(
        is_equal_approx(
            manager.get_remaining_ratio(),
            0.6
        ),
        "Remaining time ratio"
    )

    manager.update(-1.0)
    manager.update(NAN)
    manager.update(INF)

    check(
        manager.get_remaining_time() == 3.0,
        "Reject invalid delta"
    )

    manager.update(3.0)

    check(
        not manager.has_active_notification(),
        "Automatic expiration"
    )

    check(
        finished_count == 1,
        "Notification finished event"
    )

    check(
        manager.get_history().size() == 1,
        "Store expired notification"
    )

    manager.update(0.1)

    check(
        manager.get_active_notification()["id"] == "normal",
        "Start next queued notification"
    )

    check(
        manager.dismiss_active(),
        "Dismiss active notification"
    )

    check(
        manager.get_history().size() == 2,
        "Store dismissed notification"
    )

    check(
        manager.start_next(),
        "Start remaining notification"
    )

    check(
        manager.get_active_notification()["id"] == "low",
        "Low priority ordering"
    )

    manager.dismiss_active()

    check(
        not manager.start_next(),
        "Empty queue protection"
    )

    check(
        not manager.dismiss_active(),
        "Reject missing active notification"
    )

    var history := manager.get_history()
    history.clear()

    check(
        manager.get_history().size() == 3,
        "Protect history snapshot"
    )

    manager.clear_history()

    check(
        manager.get_history().is_empty(),
        "Clear notification history"
    )

    check(
        manager.publish(normal),
        "Allow notification after expiration"
    )

    var short_duration := Notification.new(
        "short", "Teste", "Mensagem",
        Notification.Category.SYSTEM,
        Notification.Priority.NORMAL,
        0.0
    )

    check(
        short_duration.duration == 1.0,
        "Clamp minimum duration"
    )

    var long_duration := Notification.new(
        "long", "Teste", "Mensagem",
        Notification.Category.SYSTEM,
        Notification.Priority.NORMAL,
        100.0
    )

    check(
        long_duration.duration == 30.0,
        "Clamp maximum duration"
    )

    var invalid_duration := Notification.new(
        "nan", "Teste", "Mensagem",
        Notification.Category.SYSTEM,
        Notification.Priority.NORMAL,
        NAN
    )

    check(
        invalid_duration.duration == 5.0,
        "Handle non-finite duration"
    )

    var capacity := NotificationManager.new()

    for i in range(NotificationManager.MAX_QUEUE):
        capacity.publish(
            create_notification("item_%d" % i)
        )

    check(
        capacity.get_pending_count() == NotificationManager.MAX_QUEUE,
        "Maximum queue capacity"
    )

    check(
        not capacity.publish(
            create_notification("overflow")
        ),
        "Reject queue overflow"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
