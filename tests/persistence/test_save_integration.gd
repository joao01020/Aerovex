extends SceneTree

const Manager = preload(
    "res://scripts/core/persistence/save_manager.gd"
)


class MockSystem extends RefCounted:
    var value := 0
    var rejected_value := -1
    var reject_all := false

    func export_save_state() -> Dictionary:
        return {"value": value}

    func validate_save_state(data: Dictionary) -> bool:
        return (
            data.get("value") is int
            and data["value"] >= 0
        )

    func restore_save_state(data: Dictionary) -> bool:
        value = data["value"]

        return (
            not reject_all
            and value != rejected_value
        )


var passed := 0
var failed := 0
var save_events := 0
var load_events := 0
var failure_events := 0
var reentrant_rejected := false


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var manager := Manager.new()

    var directory := "user://integration_test_%d_%d" % [
        OS.get_process_id(),
        Time.get_ticks_usec()
    ]

    check(
        manager.configure_directory(directory),
        "Configure isolated storage"
    )

    check(
        not manager.save_game(),
        "Reject empty registry save"
    )

    check(
        not manager.load_game(),
        "Reject empty registry load"
    )

    check(
        not manager.has_valid_save(),
        "Empty registry creates no save"
    )

    var world := MockSystem.new()
    var player := MockSystem.new()
    var finance := MockSystem.new()

    world.value = 3
    player.value = 85
    finance.value = 9223372036854775807

    check(
        manager.register_system("world", world, 10),
        "Register world through manager"
    )

    check(
        manager.register_system("finance", finance, 20),
        "Register finance through manager"
    )

    check(
        manager.register_system("player", player, 60),
        "Register player through manager"
    )

    check(
        manager.get_registered_system_count() == 3,
        "Manager registry count"
    )

    check(
        not manager.load_game(),
        "Reject missing saved game"
    )

    manager.save_completed.connect(
        func() -> void:
            save_events += 1
            reentrant_rejected = not manager.save_game()
    )

    manager.load_completed.connect(
        func() -> void:
            load_events += 1
    )

    manager.load_failed.connect(
        func(_reason: String) -> void:
            failure_events += 1
    )

    check(
        manager.save_game(),
        "Save all registered systems"
    )

    check(
        manager.has_valid_save(),
        "Detect complete save"
    )

    check(
        save_events == 1,
        "Save completion emitted once"
    )

    check(
        reentrant_rejected,
        "Reject reentrant save"
    )

    world.value = 7
    player.value = 20
    finance.value = 100

    check(
        manager.load_game(),
        "Restore complete game"
    )

    check(
        world.value == 3
        and player.value == 85
        and finance.value == 9223372036854775807,
        "Restore exact system values"
    )

    check(
        load_events == 1,
        "Load completion emitted once"
    )

    check(
        not manager.is_busy(),
        "Release busy state"
    )

    world.value = 9
    player.value = 40
    finance.value = 500

    player.rejected_value = 85

    check(
        not manager.load_game(),
        "Detect system restoration failure"
    )

    check(
        world.value == 9
        and player.value == 40
        and finance.value == 500,
        "Restore previous live state on failure"
    )

    check(
        failure_events == 1,
        "Load failure emitted once"
    )

    check(
        not manager.restoration_compromised,
        "Successful rollback preserves manager"
    )

    check(
        manager.has_valid_save(),
        "Failed restoration preserves saved file"
    )

    player.rejected_value = -1

    check(
        manager.load_game(),
        "Retry restoration successfully"
    )

    check(
        manager.unregister_system("player"),
        "Unregister system through manager"
    )

    check(
        not manager.load_game(),
        "Reject incompatible registry"
    )

    check(
        manager.register_system("player", player, 60),
        "Register system again"
    )

    check(
        manager.load_game(),
        "Restore after registry recovery"
    )

    player.reject_all = true

    check(
        not manager.load_game(),
        "Detect unrecoverable restoration"
    )

    check(
        manager.restoration_compromised,
        "Detect failed rollback"
    )

    check(
        not manager.save_game(),
        "Block save after failed rollback"
    )

    check(
        not manager.save_snapshot({"world": {}}),
        "Block direct save after failed rollback"
    )

    check(
        manager.has_valid_save(),
        "Preserve disk snapshot after failed rollback"
    )

    var storage = manager.storage

    manager.free()

    for path in [
        storage.get_primary_path(),
        storage.get_backup_path(),
        storage.get_temporary_path(),
        storage.get_backup_path() + ".tmp"
    ]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(path)

    DirAccess.remove_absolute(storage.directory)

    print("===== SAVE INTEGRATION TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)
