extends SceneTree

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

const Contract = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func _initialize() -> void:
    var manager := MissionManager.new()
    var mission := Mission.new(
        "test-mission",
        "Test mission",
        "Suspension test",
        "Test contractor",
        500
    )

    check(
        not mission.suspend(),
        "Available mission cannot be suspended"
    )

    check(
        not mission.resume(),
        "Available mission cannot be resumed"
    )

    check(
        not manager.has_suspended_mission(),
        "Manager starts without suspended missions"
    )

    check(
        not manager.suspend_mission("unknown"),
        "Unknown mission suspension rejected"
    )

    check(
        not manager.resume_mission("unknown"),
        "Unknown mission resumption rejected"
    )


    var contract := Contract.create()
    var id := Contract.MISSION_ID

    check(
        manager.register_mission(contract),
        "Real contract registered"
    )

    check(
        manager.accept_mission(id),
        "Real contract accepted"
    )

    check(
        manager.advance_objective(
            id, Contract.POSITION_DRONE, 1.0
        ),
        "First objective completed"
    )

    check(
        manager.advance_objective(
            id, Contract.START_MONITORING, 0.5
        ),
        "Second objective partially completed"
    )

    var previous_progress := contract.get_progress_ratio()
    var previous_count := contract.get_completed_count()

    check(
        contract.state == Mission.State.IN_PROGRESS,
        "Contract is in progress"
    )

    check(
        manager.suspend_mission(id),
        "Active contract suspended"
    )

    check(
        contract.state == Mission.State.SUSPENDED,
        "Suspended state assigned"
    )

    check(
        manager.has_suspended_mission(),
        "Manager recognizes suspended contract"
    )

    check(
        manager.get_suspended_mission() == contract,
        "Correct suspended contract returned"
    )

    check(
        not manager.has_active_mission(),
        "Suspended contract is not active"
    )

    check(
        is_equal_approx(
            contract.get_progress_ratio(),
            previous_progress
        ),
        "Total progress preserved"
    )

    check(
        contract.get_completed_count() == previous_count,
        "Completed objectives preserved"
    )

    check(
        is_equal_approx(
            contract.get_objective(
                Contract.START_MONITORING
            ).progress,
            0.5
        ),
        "Partial objective progress preserved"
    )

    check(
        not manager.advance_objective(
            id, Contract.START_MONITORING, 0.5
        ),
        "Progress blocked during suspension"
    )

    check(
        not contract.advance_objective(
            Contract.START_MONITORING, 0.5
        ),
        "Direct mission progress also blocked"
    )

    check(
        not manager.submit_mission(id),
        "Suspended contract submission blocked"
    )

    check(
        not manager.abandon_mission(id),
        "Suspended contract abandonment blocked"
    )

    check(
        not manager.suspend_mission(id),
        "Repeated suspension rejected"
    )

    var another := Contract.create()
    another.mission_id = "another-contract"

    check(
        manager.register_mission(another),
        "Second contract registered"
    )

    check(
        not manager.accept_mission(another.mission_id),
        "Other contract acceptance blocked"
    )

    check(
        manager.resume_mission(id),
        "Suspended contract resumed"
    )

    check(
        contract.state == Mission.State.IN_PROGRESS,
        "Previous mission state restored"
    )

    check(
        manager.get_active_mission() == contract,
        "Original contract active again"
    )

    check(
        not manager.has_suspended_mission(),
        "Suspension cleared"
    )

    check(
        is_equal_approx(
            contract.get_progress_ratio(),
            previous_progress
        ),
        "Progress preserved after resumption"
    )

    check(
        not manager.resume_mission(id),
        "Repeated resumption rejected"
    )

    check(
        manager.advance_objective(
            id, Contract.START_MONITORING, 0.5
        ),
        "Partial objective can continue"
    )

    for objective_id in [
        Contract.CAPTURE_CREDENTIAL,
        Contract.RECOVER_DRONE,
        Contract.TRANSFER_FILE
    ]:
        check(
            manager.advance_objective(
                id, objective_id, 1.0
            ),
            "Remaining objective completed: " + objective_id
        )

    check(
        contract.state == Mission.State.READY_TO_SUBMIT,
        "Contract ready for submission"
    )

    check(
        manager.suspend_mission(id),
        "Ready contract can be suspended"
    )

    var payments: Array[int] = []

    manager.mission_submitted.connect(
        func(_mission_id: String, reward: int):
            payments.append(reward)
    )

    check(
        not manager.submit_mission(id),
        "Ready contract cannot submit while suspended"
    )

    check(
        payments.is_empty(),
        "No reward event during suspension"
    )

    check(
        manager.resume_mission(id),
        "Ready contract resumed"
    )

    check(
        contract.state == Mission.State.READY_TO_SUBMIT,
        "Ready state correctly restored"
    )

    check(
        contract.are_all_objectives_completed(),
        "All completed objectives preserved"
    )

    check(
        manager.submit_mission(id),
        "Resumed contract successfully submitted"
    )

    check(
        payments.size() == 1,
        "Exactly one reward event emitted"
    )

    check(
        payments == [Contract.REWARD],
        "Original reward preserved"
    )

    check(
        not manager.submit_mission(id),
        "Duplicate submission rejected"
    )

    check(
        payments.size() == 1,
        "Duplicate reward event prevented"
    )

    print("\n===== MISSION SUSPENSION SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
