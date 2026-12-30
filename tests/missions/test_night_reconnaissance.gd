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

const Contract = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var passed: int = 0
var total: int = 0

var reward_received: int = 0
var submission_count: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func on_mission_submitted(
    _id: String,
    reward: int
) -> void:
    reward_received += reward
    submission_count += 1


func _initialize() -> void:
    var mission := Contract.create()
    var manager := MissionManager.new()

    manager.mission_submitted.connect(
        on_mission_submitted
    )

    var objective_ids: Array[String] = [
        Contract.POSITION_DRONE,
        Contract.START_MONITORING,
        Contract.CAPTURE_CREDENTIAL,
        Contract.RECOVER_DRONE,
        Contract.TRANSFER_FILE
    ]

    check(
        mission.mission_id == Contract.MISSION_ID,
        "Contract identifier"
    )

    check(
        mission.state == Mission.State.AVAILABLE,
        "Initial contract state"
    )

    check(
        mission.reward == 184000,
        "Contract reward"
    )

    check(
        mission.get_objective_count() == 5,
        "Five contract objectives"
    )

    check(
        mission.validate_dependencies(),
        "Valid contract dependencies"
    )

    check(
        mission.get_progress_ratio() == 0.0,
        "Initial contract progress"
    )

    for index in range(objective_ids.size()):
        var id := objective_ids[index]
        var objective := mission.get_objective(id)

        check(
            objective != null,
            "Objective exists: " + id
        )

        if objective == null:
            quit(1)
            return

        check(
            objective.objective_type
                == MissionObjective.Type.CUSTOM,
            "Objective type: " + id
        )

        check(
            objective.required_progress == 1.0,
            "Required progress: " + id
        )

        check(
            objective.progress == 0.0,
            "Initial objective progress: " + id
        )

        if index == 0:
            check(
                objective.dependencies.is_empty(),
                "First objective has no dependencies"
            )
        else:
            check(
                objective.dependencies.size() == 1
                and objective.dependencies.has(
                    objective_ids[index - 1]
                ),
                "Correct dependency: " + id
            )

    check(
        manager.register_mission(mission),
        "Register contract"
    )

    check(
        not manager.advance_objective(
            Contract.MISSION_ID,
            Contract.POSITION_DRONE,
            1.0
        ),
        "Reject progress before acceptance"
    )

    check(
        manager.accept_mission(Contract.MISSION_ID),
        "Accept contract"
    )

    for index in range(1, objective_ids.size()):
        check(
            not manager.advance_objective(
                Contract.MISSION_ID,
                objective_ids[index],
                1.0
            ),
            "Reject premature objective: "
                + objective_ids[index]
        )

    for index in range(objective_ids.size()):
        var id := objective_ids[index]

        check(
            mission.can_advance_objective(id),
            "Unlock objective: " + id
        )

        check(
            not manager.submit_mission(
                Contract.MISSION_ID
            ),
            "Reject incomplete submission: " + id
        )

        check(
            manager.advance_objective(
                Contract.MISSION_ID,
                id,
                1.0
            ),
            "Complete objective: " + id
        )

        check(
            mission.get_completed_count() == index + 1,
            "Correct completed count: " + id
        )

        check(
            is_equal_approx(
                mission.get_progress_ratio(),
                float(index + 1) / objective_ids.size()
            ),
            "Correct aggregate progress: " + id
        )

        check(
            not manager.advance_objective(
                Contract.MISSION_ID,
                id,
                1.0
            ),
            "Reject duplicate completion: " + id
        )

    check(
        mission.get_completed_count() == 5,
        "All contract objectives completed"
    )

    check(
        mission.state == Mission.State.READY_TO_SUBMIT,
        "Contract ready for submission"
    )

    check(
        reward_received == 0,
        "No reward before submission"
    )

    check(
        submission_count == 0,
        "No premature submission event"
    )

    check(
        manager.submit_mission(Contract.MISSION_ID),
        "Submit completed contract"
    )

    check(
        mission.state == Mission.State.COMPLETED,
        "Contract completed"
    )

    check(
        reward_received == 184000,
        "Correct reward event"
    )

    check(
        not manager.submit_mission(Contract.MISSION_ID),
        "Reject duplicate submission"
    )

    check(
        submission_count == 1,
        "Single submission event"
    )

    check(
        reward_received == 184000,
        "Prevent duplicate reward"
    )

    var fresh := Contract.create()

    check(
        fresh != mission,
        "Independent contract instance"
    )

    check(
        fresh.get_completed_count() == 0,
        "Independent objective progress"
    )

    check(
        fresh.state == Mission.State.AVAILABLE,
        "Independent contract state"
    )

    check(
        fresh.get_progress_ratio() == 0.0,
        "Independent aggregate progress"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
