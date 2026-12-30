extends SceneTree

const MissionService = preload(
    "res://scripts/missions/mission_service.gd"
)

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const Contract = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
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
    var service := MissionService.new()
    var manager := service.get_manager()
    var inbox := service.get_inbox()

    check(
        not service.receive_initial_offer(),
        "Reject offer before initialization"
    )

    check(
        service.initialize(),
        "Initialize mission service"
    )

    check(
        manager.get_mission_count() == 0,
        "No premature contract registration"
    )

    check(
        service.initialize(),
        "Repeated initialization"
    )

    check(
        service.get_manager() == manager,
        "Preserve manager instance"
    )

    check(
        service.get_inbox() == inbox,
        "Preserve inbox instance"
    )

    check(
        service.receive_initial_offer(),
        "Receive initial contract offer"
    )

    check(
        not service.receive_initial_offer(),
        "Reject duplicate contract offer"
    )

    check(
        manager.get_mission_count() == 0,
        "Pending offer remains unregistered"
    )

    check(
        inbox.accept_offer(Contract.MISSION_ID),
        "Accept initial contract"
    )

    check(
        manager.get_mission_count() == 1,
        "Register accepted contract"
    )

    var mission := manager.get_mission(
        Contract.MISSION_ID
    )

    if mission == null:
        printerr("[FAIL] Accepted mission unavailable")
        service.free()
        quit(1)
        return

    check(
        mission.state == Mission.State.ACCEPTED,
        "Accepted mission state"
    )

    check(
        mission.reward == 184000,
        "Correct mission reward"
    )

    check(
        mission.get_progress_ratio() == 0.0,
        "Initial mission progress"
    )

    var objectives: Array[String] = [
        Contract.POSITION_DRONE,
        Contract.START_MONITORING,
        Contract.CAPTURE_CREDENTIAL,
        Contract.RECOVER_DRONE,
        Contract.TRANSFER_FILE
    ]

    check(
        not manager.advance_objective(
            Contract.MISSION_ID,
            Contract.TRANSFER_FILE,
            1.0
        ),
        "Reject premature file transfer"
    )

    check(
        not manager.submit_mission(Contract.MISSION_ID),
        "Reject premature submission"
    )

    for objective_id in objectives:
        check(
            mission.can_advance_objective(objective_id),
            "Unlock objective: " + objective_id
        )

        check(
            manager.advance_objective(
                Contract.MISSION_ID,
                objective_id,
                1.0
            ),
            "Complete objective: " + objective_id
        )

        check(
            mission.get_objective(
                objective_id
            ).is_completed(),
            "Preserve objective: " + objective_id
        )

    check(
        mission.state == Mission.State.READY_TO_SUBMIT,
        "Mission ready for submission"
    )

    check(
        mission.get_progress_ratio() == 1.0,
        "Full mission progress"
    )

    check(
        manager.submit_mission(Contract.MISSION_ID),
        "Submit completed mission"
    )

    check(
        mission.state == Mission.State.COMPLETED,
        "Completed mission state"
    )

    check(
        not manager.submit_mission(Contract.MISSION_ID),
        "Reject duplicate submission"
    )

    var second_service := MissionService.new()
    second_service.initialize()

    check(
        second_service.get_manager() != manager,
        "Independent service instances"
    )

    check(
        second_service.get_manager().get_mission_count() == 0,
        "Independent mission state"
    )

    service.free()
    second_service.free()

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
