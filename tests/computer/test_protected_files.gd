extends SceneTree

const Filesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

const Interpreter = preload(
    "res://scripts/computer/core/command_interpreter.gd"
)

var passed: int = 0
var failed: int = 0


class MockAtmosphere:
    func get_world_time() -> String:
        return "23:00"


func _initialize() -> void:
    var fs := Filesystem.new()
    var path := USBData.DOWNLOAD_PATH

    check(
        fs.write_protected_file(path, "Protected data"),
        "Create protected file"
    )

    check(fs.is_file(path), "Protected file exists")

    check(
        fs.is_protected_file(path),
        "File protection enabled"
    )

    check(
        fs.read_file(path) != "Protected data",
        "Protected content unavailable"
    )

    check(
        not fs.write_file(path, "Modified"),
        "Reject protected file modification"
    )

    check(
        not fs.remove_file(path),
        "Reject protected file deletion"
    )

    check(
        not fs.copy_file(path, path + ".copy"),
        "Reject protected file copy"
    )

    check(
        not fs.move_file(path, path + ".moved"),
        "Reject protected file move"
    )

    check(
        not fs.rename_file(path, "modified.txt"),
        "Reject protected file rename"
    )

    check(
        not fs.write_protected_file(path, "Replacement"),
        "Reject duplicate protected file"
    )

    var shell := Interpreter.new(fs, MockAtmosphere.new())

    check(
        shell.execute("cat " + path) != "Protected data",
        "Terminal respects file protection"
    )

    check(
        fs.write_file("/tmp/normal.txt", "Normal content"),
        "Normal file creation preserved"
    )

    check(
        fs.read_file("/tmp/normal.txt") == "Normal content",
        "Normal file reading preserved"
    )

    check(
        fs.remove_protected_file(path),
        "Internal mission cleanup"
    )

    check(
        not fs.exists(path),
        "Protected file removed by mission cleanup"
    )

    check(
        not fs.is_protected_file(path),
        "Protection metadata removed"
    )

    print("\n===== PROTECTED FILE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
