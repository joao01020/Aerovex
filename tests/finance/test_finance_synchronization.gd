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

    finance.exchange_rate_changed.connect(
        on_exchange_rate_changed
    )

    check(
        finance.get_btc_price() == 27238661,
        "Initial BTC price"
    )

    check(
        finance.format_btc(184000) == "0.00184000 BTC",
        "BTC reward formatting"
    )

    check(
        finance.estimate_brl(184000) == 50119,
        "Initial BRL estimate"
    )

    check(
        finance.format_btc_estimate(184000)
            == "≈ R$ 501,19",
        "Formatted BRL estimate"
    )

    check(
        finance.get_btc_wallet() != finance.get_bank_wallet(),
        "Independent wallets"
    )

    check(
        finance.get_bank_balance() == 0,
        "Initial bank balance"
    )

    var previous := finance.get_btc_price()
    var changed := false

    for index in range(100):
        finance.advance_market_time(600.0)

        if finance.get_btc_price() != previous:
            changed = true
            break

    check(changed, "Market price updated")

    check(events > 0, "Exchange rate signal emitted")

    check(
        finance.format_btc(184000) == "0.00184000 BTC",
        "BTC reward remains fixed"
    )

    check(
        finance.estimate_brl(184000)
            == finance.get_market().estimate_balance(184000),
        "Centralized market estimate"
    )

    check(
        finance.get_bank_balance() == 0,
        "Bank balance unaffected by market"
    )

    finance.free()

    print("")
    print("===== FINANCE SYNCHRONIZATION =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func on_exchange_rate_changed(
    _previous: int,
    _current: int
) -> void:
    events += 1


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
