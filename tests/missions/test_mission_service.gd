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

    check(
        service.initialize(),
        "Initialize mission service"
    )

    var manager := service.get_manager()

    check(
        manager != null,
        "Shared mission manager"
    )

    check(
        manager.get_mission_count() == 1,
        "Initial contract registration"
    )

    check(
        service.initialize(),
        "Repeated initialization"
    )

    check(
        manager.get_mission_count() == 1,
        "Prevent duplicate registration"
    )

    check(
        service.get_manager() == manager,
        "Preserve manager instance"
    )

    check(
        manager.get_available_missions().size() == 1,
        "Initial available contract"
    )

    check(
        manager.accept_mission(Contract.MISSION_ID),
        "Accept shared contract"
    )

    check(
        manager.advance_objective(
            Contract.MISSION_ID,
            Contract.RECORD_FACADE,
            5.0
        ),
        "Advance shared objective"
    )

    var shared_manager := service.get_manager()

    var mission := shared_manager.get_mission(
        Contract.MISSION_ID
    )

    check(
        mission.state == Mission.State.IN_PROGRESS,
        "Preserve shared mission state"
    )

    check(
        mission.get_objective(
            Contract.RECORD_FACADE
        ).progress == 5.0,
        "Preserve shared objective progress"
    )

    var second_service := MissionService.new()
    second_service.initialize()

    check(
        second_service.get_manager() != manager,
        "Independent service instances"
    )

    check(
        second_service.get_manager().get_mission(
            Contract.MISSION_ID
        ).get_progress_ratio() == 0.0,
        "Independent service progress"
    )

    service.free()
    second_service.free()

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
