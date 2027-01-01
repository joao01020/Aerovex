extends SceneTree

const Schema = preload(
    "res://scripts/core/persistence/save_schema.gd"
)

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const Storage = preload(
    "res://scripts/core/persistence/save_storage.gd"
)

const Manager = preload(
    "res://scripts/core/persistence/save_manager.gd"
)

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
    var directory := "user://persistence_test_%d_%d" % [
        OS.get_process_id(),
        Time.get_ticks_usec()
    ]

    var storage := Storage.new(directory)

    var first := Schema.create_snapshot({
        "player": {"energy": 100.0},
        "world": {"night": 1},
        "finance": {"balance": 9223372036854775807}
    })

    var second := Schema.create_snapshot({
        "player": {"energy": 60.5},
        "world": {"night": 2},
        "finance": {"balance": 184000}
    })

    check(
        Validator.validate(first),
        "Valid snapshot"
    )

    check(
        not Validator.validate({}),
        "Reject empty snapshot"
    )

    var invalid := first.duplicate(true)
    invalid["schema_version"] = 999

    check(
        not Validator.validate(invalid),
        "Reject unsupported schema"
    )

    var wrong_type := first.duplicate(true)
    wrong_type["schema_version"] = 1.0

    check(
        not Validator.validate(wrong_type),
        "Reject incorrect schema type"
    )

    check(
        not Validator.is_supported(Vector3.ZERO),
        "Reject unsupported engine types"
    )

    check(
        not Validator.is_supported(INF),
        "Reject non-finite values"
    )

    check(
        not storage.has_valid_save(),
        "Initially no saved game"
    )

    check(
        storage.write_snapshot(first),
        "Write first snapshot"
    )

    check(
        storage.has_valid_save(),
        "Detect saved game"
    )

    check(
        storage.load_snapshot() == first,
        "Restore exact first snapshot"
    )

    check(
        storage.write_snapshot(second),
        "Replace primary snapshot"
    )

    check(
        storage.read_snapshot(
            storage.get_backup_path()
        ) == first,
        "Previous snapshot preserved as backup"
    )

    check(
        storage.load_snapshot() == second,
        "Restore exact newest snapshot"
    )

    check(
        not storage.write_snapshot(invalid),
        "Reject invalid write"
    )

    check(
        storage.load_snapshot() == second,
        "Invalid write preserves primary"
    )

    var file := FileAccess.open(
        storage.get_primary_path(),
        FileAccess.WRITE
    )

    if file == null:
        check(false, "Create corruption fixture")
    else:
        file.store_string("corrupted")
        file.close()

        check(
            storage.load_snapshot() == first,
            "Recover exact backup from corrupt primary"
        )

    check(
        storage.write_snapshot(second),
        "Write after recovery"
    )

    check(
        storage.read_snapshot(
            storage.get_backup_path()
        ) == first,
        "Corrupt primary never replaces good backup"
    )

    check(
        storage.load_snapshot() == second,
        "Primary restored after recovery"
    )

    check(
        not FileAccess.file_exists(
            storage.get_temporary_path()
        ),
        "Temporary file removed after success"
    )

    var manager := Manager.new()

    check(
        manager.configure_directory(directory),
        "Configure manager storage"
    )

    check(
        manager.has_valid_save(),
        "Manager detects existing save"
    )

    check(
        manager.save_snapshot({
            "world": {"night": 3}
        }),
        "Manager saves snapshot"
    )

    var loaded := manager.load_snapshot()

    check(
        loaded.get("systems", {}) == {
            "world": {"night": 3}
        },
        "Manager restores exact systems"
    )

    check(
        not manager.is_busy(),
        "Manager releases busy state"
    )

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

    print("===== SAVE FOUNDATION TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)
