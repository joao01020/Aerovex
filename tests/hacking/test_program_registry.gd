extends SceneTree

const ProgramRegistry = preload(
    "res://scripts/hacking/program_registry.gd"
)

const JohnHacked = preload(
    "res://scripts/hacking/john_hacked.gd"
)

var passed: int = 0
var failed: int = 0
var change_count: int = 0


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
    var registry := ProgramRegistry.new()
    var program := JohnHacked.get_information()

    registry.programs_changed.connect(
        func() -> void:
            change_count += 1
    )

    check(
        registry.get_program_count() == 0,
        "Initially empty registry"
    )

    check(
        not registry.register_program("", "Test", "", "1"),
        "Reject empty identifier"
    )

    check(
        not registry.register_program("test", "", "", "1"),
        "Reject empty name"
    )

    check(
        registry.register_program(
            program["id"],
            program["name"],
            program["description"],
            program["version"]
        ),
        "Register JohnHacked"
    )

    check(
        registry.has_program("john_hacked"),
        "Program exists"
    )

    check(
        registry.get_program_count() == 1,
        "Program count updated"
    )

    check(
        change_count == 1,
        "Registration event emitted"
    )

    check(
        not registry.register_program(
            "john_hacked", "Duplicate", "", "1"
        ),
        "Reject duplicate program"
    )

    check(
        registry.get_program("john_hacked")["name"]
        == "JohnHacked",
        "Correct program name"
    )

    check(
        registry.get_program("john_hacked")["version"]
        == "0.1.0",
        "Correct program version"
    )

    check(
        registry.get_program("unknown").is_empty(),
        "Unknown program returns empty dictionary"
    )

    check(
        registry.get_programs().size() == 1,
        "List installed programs"
    )

    var information := registry.get_program("john_hacked")
    information["name"] = "Modified"

    check(
        registry.get_program("john_hacked")["name"]
        == "JohnHacked",
        "Program information protected"
    )

    var programs := registry.get_programs()
    programs[0]["name"] = "Modified"

    check(
        registry.get_program("john_hacked")["name"]
        == "JohnHacked",
        "Program list protected"
    )

    check(
        not str(program["introduction"]).is_empty(),
        "Beginner introduction available"
    )

    check(
        registry.remove_program("john_hacked"),
        "Remove installed program"
    )

    check(
        not registry.has_program("john_hacked"),
        "Program removed"
    )

    check(
        registry.get_program_count() == 0,
        "Registry empty after removal"
    )

    check(
        not registry.remove_program("unknown"),
        "Reject unknown removal"
    )

    check(
        change_count == 2,
        "Correct change event count"
    )

    print("")
    print("===== PROGRAM REGISTRY TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
