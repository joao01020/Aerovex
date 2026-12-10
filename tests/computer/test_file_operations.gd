extends SceneTree

const Filesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

var total: int = 0
var failures: int = 0


func check(condition: bool, description: String) -> void:
    total += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var fs = Filesystem.new()

    var source := "~/Documents/test.txt"
    var copy := "~/Downloads/test.txt"
    var moved := "~/Projects/test.txt"
    var renamed := "~/Projects/renamed.txt"

    check(fs.write_file(source, "Hello"), "Create source")
    check(fs.exists(source), "File exists")
    check(fs.exists("~/Documents"), "Directory exists")
    check(not fs.exists("~/missing"), "Missing path")

    check(fs.copy_file(source, copy), "Copy file")
    check(fs.is_file(source), "Preserve original")
    check(fs.read_file(copy) == "Hello", "Preserve copied content")
    check(not fs.copy_file(source, copy), "Reject overwrite")
    check(not fs.copy_file("~/missing", copy), "Reject missing source")
    check(not fs.copy_file(source, "~/missing/test.txt"), "Reject missing parent")
    check(not fs.copy_file(source, "~/Downloads"), "Reject directory conflict")

    check(fs.move_file(copy, moved), "Move file")
    check(not fs.exists(copy), "Remove old path")
    check(fs.read_file(moved) == "Hello", "Preserve moved content")
    check(not fs.move_file(moved, source), "Reject move overwrite")
    check(not fs.move_file(moved, "~/missing/test.txt"), "Reject invalid move")
    check(fs.exists(moved), "Preserve source after failed move")

    check(fs.rename_file(moved, "renamed.txt"), "Rename file")
    check(not fs.exists(moved), "Remove previous name")
    check(fs.read_file(renamed) == "Hello", "Preserve renamed content")
    check(not fs.rename_file(renamed, ""), "Reject empty name")
    check(not fs.rename_file(renamed, ".."), "Reject parent name")
    check(not fs.rename_file(renamed, "folder/test.txt"), "Reject invalid name")
    check(not fs.rename_file(renamed, "folder\\test.txt"), "Reject backslash")
    check(fs.exists(renamed), "Preserve file after invalid rename")

    print("\nResults: ", total - failures, "/", total, " tests passed.")

    quit(0 if failures == 0 else 1)
