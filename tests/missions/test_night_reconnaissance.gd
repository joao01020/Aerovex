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

    check(
        mission.mission_id == Contract.MISSION_ID,
        "Contract identifier"
    )

    check(
        mission.state == Mission.State.AVAILABLE,
        "Initial contract state"
    )

    check(
        mission.reward == 500,
        "Contract reward"
    )

    check(
        mission.get_objective_count() == 7,
        "Seven contract objectives"
    )

    check(
        mission.validate_dependencies(),
        "Valid contract dependencies"
    )

    var recording_ids: Array[String] = [
        Contract.RECORD_FACADE,
        Contract.RECORD_OFFICE,
        Contract.RECORD_ROOFTOP,
        Contract.RECORD_SIDE_ENTRANCE
    ]

    for id in recording_ids:
        var objective := mission.get_objective(id)

        check(
            objective != null,
            "Recording objective exists: " + id
        )

        if objective == null:
            continue

        check(
            objective.objective_type
                == MissionObjective.Type.RECORDING,
            "Recording objective type: " + id
        )

        check(
            objective.dependencies.is_empty(),
            "Independent recording: " + id
        )

    var wifi := mission.get_objective(
        Contract.RECOVER_WIFI
    )

    var server := mission.get_objective(
        Contract.RECOVER_SERVER
    )

    var access_file := mission.get_objective(
        Contract.RECOVER_ACCESS_FILE
    )

    check(
        wifi.objective_type
            == MissionObjective.Type.NETWORK_ACCESS,
        "Network objective type"
    )

    check(
        server.objective_type
            == MissionObjective.Type.SERVER_ACCESS,
        "Server objective type"
    )

    check(
        access_file.objective_type
            == MissionObjective.Type.FILE_RECOVERY,
        "File recovery objective type"
    )

    check(
        wifi.required_progress == 20.0,
        "Network operation duration"
    )

    check(
        server.required_progress == 30.0,
        "Server operation duration"
    )

    check(
        access_file.required_progress == 15.0,
        "File recovery duration"
    )

    check(
        server.dependencies.has(Contract.RECOVER_WIFI),
        "Server requires network credentials"
    )

    check(
        access_file.dependencies.has(Contract.RECOVER_SERVER),
        "File requires server credentials"
    )

    check(
        manager.register_mission(mission),
        "Register night reconnaissance contract"
    )

    check(
        manager.accept_mission(Contract.MISSION_ID),
        "Accept night reconnaissance contract"
    )

    check(
        not manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECOVER_SERVER,
            30.0
        ),
        "Reject premature server access"
    )

    check(
        not manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECOVER_ACCESS_FILE,
            15.0
        ),
        "Reject premature file recovery"
    )

    for id in recording_ids:
        var objective := mission.get_objective(id)

        check(
            manager.advance_objective(
                Contract.MISSION_ID,
                id,
                objective.required_progress
            ),
            "Complete recording: " + id
        )

    check(
        mission.get_completed_count() == 4,
        "All visual objectives completed"
    )

    check(
        not manager.submit_mission(Contract.MISSION_ID),
        "Reject incomplete contract submission"
    )

    check(
        manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECOVER_WIFI,
            20.0
        ),
        "Recover virtual network credentials"
    )

    check(
        manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECOVER_SERVER,
            30.0
        ),
        "Recover virtual server credentials"
    )

    check(
        manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECOVER_ACCESS_FILE,
            15.0
        ),
        "Recover virtual access file"
    )

    check(
        mission.get_completed_count() == 7,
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
        manager.submit_mission(Contract.MISSION_ID),
        "Submit night reconnaissance contract"
    )

    check(
        mission.state == Mission.State.COMPLETED,
        "Contract completed"
    )

    check(
        reward_received == 500,
        "Correct reward event"
    )

    check(
        not manager.submit_mission(Contract.MISSION_ID),
        "Reject duplicate contract submission"
    )

    check(
        submission_count == 1,
        "Single submission event"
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

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
