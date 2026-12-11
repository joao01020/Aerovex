extends SceneTree

const FinanceService = preload(
    "res://scripts/finance/finance_service.gd"
)

var passed: int = 0
var failed: int = 0
var payment_count: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)


func on_payment_received(
    _mission_id: String,
    _amount: int
) -> void:
    payment_count += 1


func _initialize() -> void:
    var finance := FinanceService.new()

    finance.payment_received.connect(
        on_payment_received
    )

    check(
        finance.get_balance() == 0,
        "Initial balance is zero"
    )

    check(
        finance.reward_mission(
            "night_reconnaissance",
            500,
            "Acesso silencioso"
        ),
        "Mission payment accepted"
    )

    check(
        finance.get_balance() == 500,
        "Mission reward credited"
    )

    check(
        finance.has_received_reward(
            "night_reconnaissance"
        ),
        "Mission payment registered"
    )

    check(
        payment_count == 1,
        "Payment signal emitted"
    )

    check(
        not finance.reward_mission(
            "night_reconnaissance",
            500,
            "Acesso silencioso"
        ),
        "Duplicate mission payment rejected"
    )

    check(
        finance.get_balance() == 500,
        "Duplicate payment preserves balance"
    )

    check(
        payment_count == 1,
        "Duplicate payment emits no signal"
    )

    check(
        not finance.reward_mission(
            "", 500, "Invalid"
        ),
        "Empty mission ID rejected"
    )

    check(
        not finance.reward_mission(
            "invalid", -500, "Invalid"
        ),
        "Negative reward rejected"
    )

    check(
        finance.reward_mission(
            "second_mission",
            750,
            "Second mission"
        ),
        "Second mission payment accepted"
    )

    check(
        finance.get_balance() == 1250,
        "Rewards accumulate correctly"
    )

    check(
        finance.get_transactions().size() == 2,
        "Financial history contains two payments"
    )

    check(
        payment_count == 2,
        "Only successful payments emit signals"
    )

    finance.free()

    print("")
    print("===== FINANCE SERVICE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
