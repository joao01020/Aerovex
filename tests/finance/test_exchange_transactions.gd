extends SceneTree

const FinanceService = preload(
    "res://scripts/finance/finance_service.gd"
)

var passed: int = 0
var failed: int = 0
var events: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var finance := FinanceService.new()
    root.add_child(finance)

    finance.conversion_completed.connect(
        on_conversion_completed
    )

    check(
        finance.reward_mission(
            "test_contract",
            184000,
            "Test contract"
        ),
        "Bitcoin mission payment"
    )

    check(
        finance.get_balance() == 184000,
        "Initial Bitcoin balance"
    )

    check(
        finance.get_bank_balance() == 0,
        "Initial bank balance"
    )

    check(
        finance.convert_btc_to_brl(
            "invalid",
            200000
        ).is_empty(),
        "Insufficient balance rejected"
    )

    check(
        finance.convert_btc_to_brl(
            "zero",
            0
        ).is_empty(),
        "Zero conversion rejected"
    )

    check(
        finance.convert_btc_to_brl(
            "negative",
            -100
        ).is_empty(),
        "Negative conversion rejected"
    )

    check(
        finance.convert_btc_to_brl(
            "",
            92000
        ).is_empty(),
        "Empty conversion ID rejected"
    )

    check(
        finance.get_balance() == 184000,
        "Rejected conversions preserve BTC"
    )

    var result := finance.convert_btc_to_brl(
        "conversion_001",
        92000
    )

    check(
        not result.is_empty(),
        "Partial conversion completed"
    )

    check(
        finance.get_balance() == 92000,
        "Bitcoin correctly debited"
    )

    check(
        finance.get_bank_balance() == 24808,
        "Bank correctly credited"
    )

    check(
        finance.convert_btc_to_brl(
            "conversion_001",
            92000
        ).is_empty(),
        "Duplicate conversion rejected"
    )

    check(
        finance.get_balance() == 92000,
        "Duplicate does not debit BTC"
    )

    check(
        finance.get_bank_balance() == 24808,
        "Duplicate does not credit bank"
    )

    check(
        finance.get_conversion_history().size() == 1,
        "Conversion history recorded"
    )

    var bank_before := finance.get_bank_balance()

    finance.advance_market_time(600.0)

    check(
        finance.get_bank_balance() == bank_before,
        "Bank unaffected by market changes"
    )

    var expected := finance.get_exchange_quote(92000)

    var second := finance.convert_btc_to_brl(
        "conversion_002",
        92000
    )

    check(
        not second.is_empty(),
        "Remaining Bitcoin converted"
    )

    check(
        finance.get_balance() == 0,
        "Bitcoin wallet emptied"
    )

    check(
        finance.get_bank_balance()
            == bank_before + int(expected["net_cents"]),
        "Updated market price applied"
    )

    check(
        finance.get_conversion_history().size() == 2,
        "Both conversions recorded"
    )

    check(events == 2, "Conversion events emitted")

    var history := finance.get_conversion_history()
    history.clear()

    check(
        finance.get_conversion_history().size() == 2,
        "Conversion history protected"
    )

    finance.free()

    print("")
    print("===== EXCHANGE TRANSACTIONS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func on_conversion_completed(
    _information: Dictionary
) -> void:
    events += 1


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
