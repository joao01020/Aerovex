extends SceneTree

const ContractInbox = preload(
    "res://scripts/missions/contract_inbox.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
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
    var manager := MissionManager.new()
    var inbox := ContractInbox.new(manager)

    var id := Contract.MISSION_ID

    check(
        inbox.get_pending_count() == 0,
        "Initial empty inbox"
    )

    check(
        inbox.get_all_offers().is_empty(),
        "Initial offer list"
    )

    check(
        not inbox.receive_offer(null),
        "Reject null offer"
    )

    check(
        not inbox.accept_offer("unknown"),
        "Reject unknown acceptance"
    )

    check(
        not inbox.decline_offer("unknown"),
        "Reject unknown decline"
    )

    check(
        inbox.receive_offer(Contract.create()),
        "Receive contract offer"
    )

    check(
        inbox.has_offer(id),
        "Find received offer"
    )

    check(
        inbox.get_pending_count() == 1,
        "Pending offer count"
    )

    check(
        not inbox.receive_offer(Contract.create()),
        "Prevent duplicate offers"
    )

    check(
        manager.get_mission_count() == 0,
        "Pending offer hidden from mission manager"
    )

    var information := inbox.get_offer(id)

    check(
        information.has("summary"),
        "Offer contains summary"
    )

    check(
        not str(information["summary"]).is_empty(),
        "Offer summary is not empty"
    )

    check(
        str(information["summary"]).length()
            < str(information["description"]).length(),
        "Summary shorter than full description"
    )

    check(
        information["summary"] == Contract.create().summary,
        "Original contract summary preserved"
    )


    check(
        information["reward"] == 184000,
        "Offer reward"
    )

    check(
        information["state"] == ContractInbox.OfferState.PENDING,
        "Initial pending state"
    )

    check(
        inbox.get_pending_offers().size() == 1,
        "Retrieve pending offers"
    )

    check(
        inbox.accept_offer(id),
        "Accept contract offer"
    )

    check(
        inbox.get_pending_count() == 0,
        "Remove accepted offer from pending list"
    )

    check(
        manager.get_mission_count() == 1,
        "Register accepted mission"
    )

    check(
        manager.get_mission(id).state == Mission.State.ACCEPTED,
        "Accepted mission state"
    )

    check(
        inbox.get_offer(id)["state"] == ContractInbox.OfferState.ACCEPTED,
        "Preserve accepted offer history"
    )

    check(
        not inbox.accept_offer(id),
        "Prevent repeated acceptance"
    )

    check(
        not inbox.decline_offer(id),
        "Prevent decline after acceptance"
    )

    var second_manager := MissionManager.new()
    var second_inbox := ContractInbox.new(second_manager)

    check(
        second_inbox.receive_offer(Contract.create()),
        "Receive independent offer"
    )

    check(
        second_inbox.decline_offer(id),
        "Decline contract offer"
    )

    check(
        second_inbox.get_pending_count() == 0,
        "Remove declined offer from pending list"
    )

    check(
        second_manager.get_mission_count() == 0,
        "Declined offer does not register mission"
    )

    check(
        second_inbox.get_offer(id)["state"] == ContractInbox.OfferState.DECLINED,
        "Preserve declined offer history"
    )

    check(
        not second_inbox.accept_offer(id),
        "Prevent acceptance after decline"
    )

    check(
        not second_inbox.decline_offer(id),
        "Prevent repeated decline"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
