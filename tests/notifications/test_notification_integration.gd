extends SceneTree

const Notification = preload(
    "res://scripts/notifications/notification.gd"
)

const NotificationService = preload(
    "res://scripts/notifications/notification_service.gd"
)

const NotificationHUD = preload(
    "res://scripts/notifications/notification_hud.gd"
)

const MissionService = preload(
    "res://scripts/missions/mission_service.gd"
)

const ContractNotification = preload(
    "res://scripts/missions/contract_notification.gd"
)

const Contract = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var passed: int = 0
var total: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var world := Node.new()
    root.add_child(world)

    var missions := MissionService.new()
    missions.name = "MissionService"
    world.add_child(missions)

    var service := NotificationService.new()
    service.name = "NotificationService"
    world.add_child(service)

    service.set_process(false)

    var hud := NotificationHUD.new()
    hud.name = "NotificationHUD"
    world.add_child(hud)

    var manager := service.get_manager()

    check(
        manager != null,
        "Notification manager available"
    )

    check(
        hud.manager == manager,
        "HUD uses shared notification manager"
    )

    check(
        not hud.panel.visible,
        "HUD initially hidden"
    )

    check(
        hud.layer == 10,
        "Independent notification layer"
    )

    check(
        service.publish(
            "integration_test",
            "Teste de integração",
            "Notificação funcionando.",
            Notification.Category.SYSTEM
        ),
        "Publish notification through service"
    )

    check(
        manager.get_pending_count() == 1,
        "Service publishes to shared queue"
    )

    manager.start_next()

    check(
        hud.panel.visible,
        "HUD displays active notification"
    )

    check(
        hud.title_label.text == "Teste de integração",
        "HUD notification title"
    )

    check(
        hud.message_label.text == "Notificação funcionando.",
        "HUD notification message"
    )

    check(
        hud.category_label.text == "SISTEMA",
        "HUD notification category"
    )

    manager.update(2.0)
    hud._process(0.0)

    check(
        is_equal_approx(
            hud.progress_bar.value,
            0.6
        ),
        "HUD countdown synchronization"
    )

    manager.update(3.0)

    check(
        not manager.has_active_notification(),
        "Service notification expiration"
    )

    await create_timer(0.4).timeout

    check(
        not hud.panel.visible,
        "HUD hidden after exit animation"
    )

    var bridge := ContractNotification.new()
    bridge.name = "ContractNotification"
    world.add_child(bridge)

    bridge.announce_initial_contract()

    check(
        manager.get_pending_count() == 1,
        "Initial contract notification queued"
    )

    bridge.announce_initial_contract()

    check(
        manager.get_pending_count() == 1,
        "Prevent duplicate contract notification"
    )

    manager.start_next()

    var information := manager.get_active_notification()

    check(
        information["id"] == "initial_contract_available",
        "Initial contract notification identifier"
    )

    check(
        information["category"] == Notification.Category.CONTRACT,
        "Contract notification category"
    )

    check(
        hud.category_label.text == "CONTRATOS",
        "Contract category displayed"
    )

    manager.dismiss_active()

    check(
        missions.get_manager().accept_mission(
            Contract.MISSION_ID
        ),
        "Accept initial contract"
    )

    bridge.announce_initial_contract()

    check(
        manager.get_pending_count() == 0,
        "Suppress notification after acceptance"
    )

    world.free()

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
