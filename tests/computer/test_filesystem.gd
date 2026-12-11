extends SceneTree

const Filesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

const Interpreter = preload(
    "res://scripts/computer/core/command_interpreter.gd"
)

var failures: int = 0
var total: int = 0


class MockAtmosphere:
    func get_world_time() -> String:
        return "14:30"


func check(condition: bool, description: String) -> void:
    total += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var fs = Filesystem.new()

    check(fs.is_directory("/"), "Root exists")

    check(
        fs.is_directory("/home/player"),
        "Home exists"
    )

    check(
        fs.normalize("~/Projects") == "/home/player/Projects",
        "Home expansion"
    )

    check(
        fs.normalize("/../../..") == "/",
        "Root traversal protection"
    )

    check(
        fs.normalize("../Downloads", "/home/player/Projects")
        == "/home/player/Downloads",
        "Relative path resolution"
    )

    check(
        fs.make_directory("/home/player/Projects/drone"),
        "Create directory"
    )

    check(
        not fs.make_directory("/home/player/Projects/drone"),
        "Reject duplicate directory"
    )

    check(
        not fs.make_directory("/missing/drone"),
        "Reject missing parent"
    )

    var file := "/home/player/Projects/drone/main.hurtip"

    check(
        fs.write_file(file, "view(123)"),
        "Create file"
    )

    check(fs.is_file(file), "File exists")

    check(
        fs.read_file(file) == "view(123)",
        "Read file"
    )

    check(
        fs.list_directory(file.get_base_dir()).has("main.hurtip"),
        "List directory"
    )

    check(
        not fs.make_directory(file),
        "Reject file-directory conflict"
    )

    check(
        fs.write_file(file, "updated"),
        "Update file"
    )

    check(
        fs.read_file(file) == "updated",
        "Read updated file"
    )

    check(fs.remove_file(file), "Remove file")

    check(
        not fs.is_file(file),
        "Removed file no longer exists"
    )

    var shell = Interpreter.new(fs, MockAtmosphere.new())

    check(
        shell.execute("pwd") == "/home/player",
        "Shell initial directory"
    )

    check(
        shell.execute("whoami") == "player",
        "Shell username"
    )

    check(
        shell.execute("hostname") == "localhost",
        "Shell hostname"
    )

    check(
        shell.execute("date") == "14:30",
        "Shell world clock"
    )

    check(
        shell.execute("ls").contains("Projects/"),
        "Shell list directory"
    )

    check(
        shell.execute("cd Projects") == "",
        "Shell change directory"
    )

    check(
        shell.execute("pwd") == "/home/player/Projects",
        "Shell current directory"
    )

    check(
        shell.execute("mkdir workspace") == "",
        "Shell create directory"
    )

    check(
        shell.execute("cd workspace") == "",
        "Shell enter directory"
    )

    check(
        shell.execute("touch test.txt") == "",
        "Shell create file"
    )

    check(
        shell.execute("write test.txt Hello world") == "",
        "Shell write file"
    )

    check(
        shell.execute("cat test.txt") == "Hello world",
        "Shell read file"
    )

    check(
        shell.execute("touch test.txt") == ""
        and shell.execute("cat test.txt") == "Hello world",
        "Touch preserves existing contents"
    )

    check(
        shell.execute("rm test.txt") == "",
        "Shell remove file"
    )

    check(
        not fs.is_file("/home/player/Projects/workspace/test.txt"),
        "Shared filesystem consistency"
    )

    check(
        shell.execute("cd /missing") != "",
        "Reject invalid directory"
    )

    check(
        shell.execute("echo Hello world") == "Hello world",
        "Shell echo"
    )

    check(
        shell.execute("unknown_command").begins_with(
            "Comando não encontrado"
        ),
        "Reject unknown command"
    )

    print(
        "\nResults: ",
        total - failures, "/", total,
        " tests passed."
    )

    quit(0 if failures == 0 else 1)
