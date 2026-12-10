extends SceneTree

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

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


func create_mission() -> Mission:
    return Mission.new(
        "test_mission",
        "Contrato de teste",
        "Reconhecimento digital.",
        "Anonimo",
        500
    )


func create_objective(id: String) -> MissionObjective:
    return MissionObjective.new(
        id,
        "Objetivo de teste",
        "Descricao de teste.",
        MissionObjective.Type.CUSTOM,
        10.0
    )


func _initialize() -> void:
    var mission := create_mission()

    check(
        mission.state == Mission.State.AVAILABLE,
        "Initial mission state"
    )

    check(mission.reward == 500, "Mission reward")

    check(
        not mission.accept(),
        "Reject empty mission"
    )

    check(
        not mission.are_all_objectives_completed(),
        "Empty mission is not completed"
    )

    check(
        mission.get_progress_ratio() == 0.0,
        "Initial progress"
    )

    var wifi := create_objective("wifi")
    var server := create_objective("server")
    var access_file := create_objective("access_file")

    server.add_dependency("wifi")
    access_file.add_dependency("server")

    check(mission.add_objective(wifi), "Add Wi-Fi objective")
    check(mission.add_objective(server), "Add server objective")
    check(mission.add_objective(access_file), "Add file objective")

    check(
        not mission.add_objective(wifi),
        "Reject duplicate objective"
    )

    check(
        mission.get_objective_count() == 3,
        "Objective count"
    )

    check(
        mission.validate_dependencies(),
        "Valid dependency chain"
    )

    check(
        not mission.advance_objective("wifi", 1.0),
        "Reject progress before acceptance"
    )

    check(
        not mission.submit(),
        "Reject premature submission"
    )

    check(mission.decline(), "Decline mission")

    check(
        mission.state == Mission.State.DECLINED,
        "Declined state"
    )

    check(
        not mission.accept(),
        "Protect declined mission"
    )

    check(mission.reconsider(), "Reconsider mission")
    check(mission.accept(), "Accept mission")

    check(
        mission.state == Mission.State.ACCEPTED,
        "Accepted state"
    )

    check(
        not mission.accept(),
        "Reject duplicate acceptance"
    )

    check(
        not mission.decline(),
        "Reject decline after acceptance"
    )

    check(
        not mission.add_objective(create_objective("extra")),
        "Protect active mission structure"
    )

    check(
        not mission.advance_objective("unknown", 10.0),
        "Reject unknown objective"
    )

    check(
        not mission.advance_objective("server", 10.0),
        "Enforce Wi-Fi dependency"
    )

    check(
        not mission.advance_objective("access_file", 10.0),
        "Enforce server dependency"
    )

    check(
        not mission.advance_objective("wifi", -1.0),
        "Reject invalid progress"
    )

    check(
        mission.state == Mission.State.ACCEPTED,
        "Preserve state after invalid progress"
    )

    check(
        mission.advance_objective("wifi", 5.0),
        "Advance Wi-Fi objective"
    )

    check(
        mission.state == Mission.State.IN_PROGRESS,
        "In-progress state"
    )

    check(
        is_equal_approx(
            mission.get_progress_ratio(),
            0.5 / 3.0
        ),
        "Aggregate mission progress"
    )

    check(
        not mission.can_advance_objective("server"),
        "Reject incomplete dependency"
    )

    check(
        mission.advance_objective("wifi", 5.0),
        "Complete Wi-Fi objective"
    )

    check(
        mission.can_advance_objective("server"),
        "Unlock server objective"
    )

    check(
        mission.get_completed_count() == 1,
        "Completed objective count"
    )

    check(
        mission.advance_objective("server", 10.0),
        "Complete server objective"
    )

    check(
        mission.can_advance_objective("access_file"),
        "Unlock file objective"
    )

    check(
        not mission.submit(),
        "Reject incomplete mission submission"
    )

    check(
        mission.advance_objective("access_file", 10.0),
        "Complete file objective"
    )

    check(
        mission.are_all_objectives_completed(),
        "All objectives completed"
    )

    check(
        mission.state == Mission.State.READY_TO_SUBMIT,
        "Ready-to-submit state"
    )

    check(
        mission.get_progress_ratio() == 1.0,
        "Full mission progress"
    )

    check(mission.submit(), "Submit mission")

    check(
        mission.state == Mission.State.COMPLETED,
        "Completed state"
    )

    check(
        not mission.submit(),
        "Reject duplicate submission"
    )

    check(
        not mission.abandon(),
        "Protect completed mission"
    )

    check(
        not mission.retry(),
        "Reject completed mission retry"
    )

    var information := mission.get_information()

    check(
        information["completed_count"] == 3,
        "Mission information completed count"
    )

    check(
        information["objectives"].size() == 3,
        "Mission information objectives"
    )

    var abandoned := create_mission()
    abandoned.add_objective(create_objective("recording"))
    abandoned.accept()
    abandoned.advance_objective("recording", 5.0)

    check(abandoned.abandon(), "Abandon active mission")

    check(
        abandoned.state == Mission.State.ABANDONED,
        "Abandoned state"
    )

    check(
        not abandoned.advance_objective("recording", 5.0),
        "Protect abandoned mission"
    )

    check(abandoned.retry(), "Retry abandoned mission")

    check(
        abandoned.state == Mission.State.AVAILABLE,
        "Retry available state"
    )

    check(
        abandoned.get_progress_ratio() == 0.0,
        "Reset objectives on retry"
    )

    var invalid := create_mission()
    var missing := create_objective("missing")
    missing.add_dependency("unknown")
    invalid.add_objective(missing)

    check(
        not invalid.validate_dependencies(),
        "Reject missing dependency"
    )

    check(
        not invalid.accept(),
        "Reject invalid mission"
    )

    var circular := create_mission()
    var first := create_objective("first")
    var second := create_objective("second")

    first.add_dependency("second")
    second.add_dependency("first")

    circular.add_objective(first)
    circular.add_objective(second)

    check(
        not circular.validate_dependencies(),
        "Reject circular dependency"
    )

    check(
        not circular.accept(),
        "Reject circular mission"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
