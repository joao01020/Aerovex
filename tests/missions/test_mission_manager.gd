extends SceneTree

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

var passed: int = 0
var total: int = 0

var submission_count: int = 0
var submitted_id: String = ""
var submitted_reward: int = 0
var change_count: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func create_mission(id: String) -> Mission:
    var mission := Mission.new(
        id,
        "Contrato de teste",
        "Reconhecimento noturno.",
        "Anônimo",
        500
    )

    mission.add_objective(
        MissionObjective.new(
            "recording",
            "Gravar edifício",
            "Registre o local solicitado.",
            MissionObjective.Type.RECORDING,
            10.0
        )
    )

    return mission


func on_mission_submitted(
    id: String,
    reward: int
) -> void:
    submission_count += 1
    submitted_id = id
    submitted_reward = reward


func on_manager_changed() -> void:
    change_count += 1


func _initialize() -> void:
    var manager := MissionManager.new()

    manager.mission_submitted.connect(
        on_mission_submitted
    )

    manager.changed.connect(
        on_manager_changed
    )

    check(
        manager.get_mission_count() == 0,
        "Initial mission count"
    )

    check(
        not manager.has_active_mission(),
        "Initial active state"
    )

    check(
        manager.get_available_missions().is_empty(),
        "Initial available missions"
    )

    check(
        manager.get_mission("unknown") == null,
        "Unknown mission lookup"
    )

    check(
        not manager.register_mission(null),
        "Reject null mission"
    )

    check(
        not manager.register_mission(create_mission("")),
        "Reject empty mission identifier"
    )

    var empty := Mission.new(
        "empty",
        "Contrato vazio",
        "",
        "Anônimo",
        0
    )

    check(
        not manager.register_mission(empty),
        "Reject mission without objectives"
    )

    var invalid := create_mission("invalid")
    invalid.get_objective("recording").add_dependency("missing")

    check(
        not manager.register_mission(invalid),
        "Reject invalid dependencies"
    )

    var first := create_mission("first")
    var second := create_mission("second")

    check(
        manager.register_mission(first),
        "Register first mission"
    )

    check(
        manager.register_mission(second),
        "Register second mission"
    )

    check(
        not manager.register_mission(first),
        "Reject duplicate registration"
    )

    check(
        manager.get_mission_count() == 2,
        "Registered mission count"
    )

    check(
        manager.get_all_missions().size() == 2,
        "List registered missions"
    )

    check(
        manager.get_available_missions().size() == 2,
        "List available missions"
    )

    check(
        manager.get_mission("first") == first,
        "Mission lookup"
    )

    check(
        not manager.accept_mission("unknown"),
        "Reject unknown acceptance"
    )

    check(
        not manager.submit_mission("first"),
        "Reject premature submission"
    )

    check(
        manager.decline_mission("second"),
        "Decline available mission"
    )

    check(
        manager.get_available_missions().size() == 1,
        "Filter declined mission"
    )

    check(
        manager.reconsider_mission("second"),
        "Reconsider declined mission"
    )

    var previous_changes := change_count

    check(
        manager.accept_mission("first"),
        "Accept first mission"
    )

    check(
        change_count > previous_changes,
        "Propagate mission change"
    )

    check(
        manager.has_active_mission(),
        "Active mission state"
    )

    check(
        manager.get_active_mission() == first,
        "Active mission lookup"
    )

    check(
        not manager.accept_mission("second"),
        "Prevent simultaneous active missions"
    )

    check(
        not manager.advance_objective(
            "second", "recording", 5.0
        ),
        "Reject inactive mission progress"
    )

    check(
        not manager.advance_objective(
            "first", "unknown", 5.0
        ),
        "Reject unknown objective"
    )

    check(
        manager.advance_objective(
            "first", "recording", 5.0
        ),
        "Advance active objective"
    )

    check(
        first.get_progress_ratio() == 0.5,
        "Shared mission progress"
    )

    check(
        not manager.submit_mission("first"),
        "Reject incomplete submission"
    )

    check(
        manager.advance_objective(
            "first", "recording", 5.0
        ),
        "Complete active objective"
    )

    check(
        first.state == Mission.State.READY_TO_SUBMIT,
        "Ready-to-submit state"
    )

    check(
        manager.has_active_mission(),
        "Preserve pending submission"
    )

    check(
        not manager.accept_mission("second"),
        "Protect pending submission"
    )

    check(
        manager.submit_mission("first"),
        "Submit completed objectives"
    )

    check(
        submission_count == 1,
        "Emit submission event"
    )

    check(
        submitted_id == "first",
        "Submission mission identifier"
    )

    check(
        submitted_reward == 500,
        "Submission reward value"
    )

    check(
        not manager.submit_mission("first"),
        "Reject duplicate submission"
    )

    check(
        submission_count == 1,
        "Prevent duplicate reward event"
    )

    check(
        manager.get_completed_missions().size() == 1,
        "Completed mission history"
    )

    check(
        not manager.has_active_mission(),
        "Release completed mission"
    )

    check(
        manager.accept_mission("second"),
        "Accept subsequent mission"
    )

    check(
        manager.advance_objective(
            "second", "recording", 3.0
        ),
        "Advance subsequent mission"
    )

    check(
        manager.abandon_mission("second"),
        "Abandon active mission"
    )

    check(
        not manager.has_active_mission(),
        "Release abandoned mission"
    )

    check(
        manager.retry_mission("second"),
        "Retry abandoned mission"
    )

    check(
        second.get_progress_ratio() == 0.0,
        "Reset abandoned progress"
    )

    check(
        manager.get_available_missions().size() == 1,
        "Restore available mission"
    )

    check(
        manager.get_completed_missions().size() == 1,
        "Preserve completed history"
    )

    check(
        not manager.retry_mission("first"),
        "Protect completed mission"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
