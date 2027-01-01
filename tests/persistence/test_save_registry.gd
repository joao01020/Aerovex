extends SceneTree

const Registry = preload(
    "res://scripts/core/persistence/save_registry.gd"
)

class MockSystem extends RefCounted:
    var value: int = 0
    var rejected_value: int = -1
    var restore_count := 0

    func export_save_state() -> Dictionary:
        return {"value": value}

    func validate_save_state(data: Dictionary) -> bool:
        return (
            data.get("value") is int
            and data["value"] >= 0
        )

    func restore_save_state(data: Dictionary) -> bool:
        restore_count += 1
        value = data["value"]

        return value != rejected_value


var passed := 0
var failed := 0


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
    var registry := Registry.new()

    var player := MockSystem.new()
    var world := MockSystem.new()
    var finance := MockSystem.new()

    player.value = 100
    world.value = 1
    finance.value = 184000

    check(
        registry.get_system_count() == 0,
        "Initially empty registry"
    )

    check(
        registry.register_system("player", player, 60),
        "Register player"
    )

    check(
        registry.register_system("world", world, 10),
        "Register world"
    )

    check(
        registry.register_system("finance", finance, 20),
        "Register finance"
    )

    check(
        registry.get_system_count() == 3,
        "Correct system count"
    )

    check(
        not registry.register_system("player", world),
        "Reject duplicate identifier"
    )

    check(
        not registry.register_system("duplicate", player),
        "Reject duplicate target"
    )

    check(
        not registry.register_system("", player),
        "Reject empty identifier"
    )

    check(
        not registry.register_system("null", null),
        "Reject null target"
    )

    var invalid_target := RefCounted.new()

    check(
        not registry.register_system(
            "invalid", invalid_target
        ),
        "Reject missing persistence methods"
    )

    check(
        registry.get_ordered_ids() == [
            "world", "finance", "player"
        ],
        "Deterministic restoration priority"
    )

    var exported := registry.export_states()

    check(
        exported["ok"],
        "Export registered systems"
    )

    check(
        exported["systems"]["finance"]["value"] == 184000,
        "Export exact financial value"
    )

    exported["systems"]["player"]["value"] = 999

    check(
        player.value == 100,
        "Export cannot modify live state"
    )

    var valid := {
        "world": {"value": 2},
        "finance": {"value": 300000},
        "player": {"value": 80}
    }

    check(
        registry.restore_states(valid),
        "Restore complete valid snapshot"
    )

    check(
        world.value == 2
        and finance.value == 300000
        and player.value == 80,
        "All systems restored"
    )

    var invalid := valid.duplicate(true)
    invalid["player"]["value"] = -10

    var count := world.restore_count

    check(
        not registry.restore_states(invalid),
        "Reject invalid system state"
    )

    check(
        world.restore_count == count,
        "Validate all systems before restoration"
    )

    var missing := valid.duplicate(true)
    missing.erase("finance")

    check(
        not registry.restore_states(missing),
        "Reject incomplete snapshot"
    )

    var unknown := valid.duplicate(true)
    unknown["unknown"] = {"value": 1}

    check(
        not registry.restore_states(unknown),
        "Reject unknown system"
    )

    var failing := {
        "world": {"value": 3},
        "finance": {"value": 900000},
        "player": {"value": 50}
    }

    player.rejected_value = 50

    check(
        not registry.restore_states(failing),
        "Detect restoration failure"
    )

    check(
        world.value == 2
        and finance.value == 300000
        and player.value == 80,
        "Rollback restores all attempted systems"
    )

    check(
        not registry.rollback_failed,
        "Rollback completed successfully"
    )

    check(
        not registry.is_busy(),
        "Busy state released after failure"
    )

    check(
        registry.unregister_system("player"),
        "Unregister player"
    )

    check(
        not registry.has_system("player"),
        "Removed system unavailable"
    )

    check(
        not registry.unregister_system("unknown"),
        "Reject unknown removal"
    )

    var temporary := MockSystem.new()

    registry.register_system("temporary", temporary)
    temporary = null

    check(
        not registry.has_system("temporary"),
        "Detect released system"
    )

    check(
        not registry.export_states()["ok"],
        "Reject export with unavailable system"
    )

    registry.unregister_system("temporary")

    print("===== SAVE REGISTRY TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)
