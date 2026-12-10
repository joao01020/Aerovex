extends SceneTree

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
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
    var objective = MissionObjective.new(
        "record_facade",
        "Gravar fachada principal",
        "Registre a fachada do edificio.",
        MissionObjective.Type.RECORDING,
        10.0
    )

    check(
        objective.objective_id == "record_facade",
        "Objective identification"
    )

    check(
        objective.progress == 0.0,
        "Initial progress"
    )

    check(
        not objective.is_completed(),
        "Initial completion state"
    )

    check(
        objective.advance(3.0),
        "Advance progress"
    )

    check(
        objective.progress == 3.0,
        "Progress value"
    )

    check(
        is_equal_approx(
            objective.get_progress_ratio(),
            0.3
        ),
        "Progress ratio"
    )

    check(
        is_equal_approx(
            objective.get_progress_percentage(),
            30.0
        ),
        "Progress percentage"
    )

    check(
        not objective.advance(-1.0),
        "Reject negative progress"
    )

    check(
        not objective.advance(0.0),
        "Reject zero progress"
    )

    check(
        not objective.advance(NAN),
        "Reject NaN progress"
    )

    check(
        not objective.advance(INF),
        "Reject infinite progress"
    )

    check(
        objective.progress == 3.0,
        "Preserve progress after invalid input"
    )

    check(
        objective.advance(20.0),
        "Advance beyond requirement"
    )

    check(
        objective.progress == 10.0,
        "Clamp maximum progress"
    )

    check(
        objective.is_completed(),
        "Objective completion"
    )

    check(
        not objective.advance(1.0),
        "Protect completed objective"
    )

    check(
        not objective.complete(),
        "Reject duplicate completion"
    )

    objective.reset()

    check(
        objective.progress == 0.0,
        "Reset progress"
    )

    check(
        not objective.is_completed(),
        "Reset completion state"
    )

    check(
        objective.complete(),
        "Direct completion"
    )

    check(
        objective.is_completed(),
        "Direct completion state"
    )

    check(
        objective.add_dependency("recover_wifi"),
        "Register dependency"
    )

    check(
        not objective.add_dependency("recover_wifi"),
        "Reject duplicate dependency"
    )

    check(
        not objective.add_dependency("record_facade"),
        "Reject self dependency"
    )

    check(
        not objective.add_dependency(""),
        "Reject empty dependency"
    )

    var information: Dictionary = objective.get_information()

    check(
        information["completed"],
        "Information completion state"
    )

    check(
        information["percentage"] == 100.0,
        "Information progress percentage"
    )

    information["dependencies"].clear()

    check(
        objective.dependencies.size() == 1,
        "Protect dependency snapshot"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
