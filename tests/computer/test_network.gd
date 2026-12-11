extends SceneTree

const Network = preload(
    "res://scripts/computer/core/virtual_network.gd"
)

const Filesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

const Interpreter = preload(
    "res://scripts/computer/core/command_interpreter.gd"
)

var total: int = 0
var failures: int = 0


class MockAtmosphere:
    func get_world_time() -> String:
        return "14:30:00"


func check(condition: bool, description: String) -> void:
    total += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var network = Network.new()
    var fs = Filesystem.new()
    var shell = Interpreter.new(fs, MockAtmosphere.new())

    check(network.normalize("") == Network.HOME, "Empty address")
    check(network.normalize("TECH") == "aero://tech", "Address normalization")
    check(network.normalize("aero://tech/") == "aero://tech", "Trailing slash")
    check(not network.get_page(Network.HOME).is_empty(), "Home page")
    check(not network.get_page("tech").is_empty(), "Known page")
    check(network.get_page("missing").is_empty(), "Unknown page")
    check(network.get_page("https://example.com").is_empty(), "External address")
    check(network.search("").size() == 4, "All sites")
    check(network.search("TechNet").has("aero://tech"), "Search by title")
    check(network.search("TECHNET").has("aero://tech"), "Case insensitive search")
    check(network.search("nonexistent123").is_empty(), "Empty search results")

    check(network.download("example.hurtip", fs), "Download example")
    check(fs.is_file("~/Downloads/example.hurtip"), "Downloaded file exists")
    check(fs.read_file("~/Downloads/example.hurtip") == "view(123)\n", "Download content")
    check(not network.download("example.hurtip", fs), "Reject duplicate download")
    check(not network.download("missing.txt", fs), "Reject unknown download")
    check(network.download("drone-guide.txt", fs), "Download guide")
    check(shell.execute("cd Downloads") == "", "Terminal access to Downloads")
    check(shell.execute("ls").contains("example.hurtip"), "Shared directory listing")
    check(shell.execute("cat example.hurtip") == "view(123)\n", "Shared file content")
    check(shell.execute("rm example.hurtip") == "", "Remove downloaded file")
    check(network.download("example.hurtip", fs), "Download again after removal")

    print("\nResults: ", total - failures, "/", total, " tests passed.")

    quit(0 if failures == 0 else 1)
