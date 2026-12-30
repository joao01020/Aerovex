extends SceneTree

const FinanceService = preload(
    "res://scripts/finance/finance_service.gd"
)

const MoneyLabel = preload(
    "res://scripts/finance/money_label.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var finance := FinanceService.new()
    root.add_child(finance)

    var label := MoneyLabel.new()
    root.add_child(label)

    label.configure(finance, 184000)

    check(
        label.text == "0.00184000 BTC\n≈ R$ 501,19",
        "Initial synchronized reward"
    )

    var previous_text := label.text

    for index in range(100):
        finance.advance_market_time(600.0)

        if label.text != previous_text:
            break

    check(
        label.text != previous_text,
        "Automatic market synchronization"
    )

    check(
        label.text == finance.format_reward(184000),
        "Centralized reward consistency"
    )

    check(
        label.text.begins_with("0.00184000 BTC"),
        "Fixed Bitcoin amount"
    )

    label.set_amount(0)

    check(
        label.text == "0.00000000 BTC\n≈ R$ 0,00",
        "Zero balance formatting"
    )

    label.configure(
        finance,
        184000,
        "Recompensa: "
    )

    check(
        label.text.begins_with("Recompensa: "),
        "Custom monetary prefix"
    )

    label.configure(
        finance,
        184000,
        "",
        false,
        true
    )

    check(
        label.text == finance.format_btc_estimate(184000),
        "BRL estimate only"
    )

    label.configure(
        finance,
        184000,
        "",
        true,
        false
    )

    check(
        label.text == "0.00184000 BTC",
        "Bitcoin only"
    )

    check(
        finance.is_connected(
            "exchange_rate_changed",
            label.on_exchange_rate_changed
        ),
        "Market signal connected"
    )

    root.remove_child(label)

    check(
        not finance.is_connected(
            "exchange_rate_changed",
            label.on_exchange_rate_changed
        ),
        "Market signal disconnected"
    )

    label.free()
    finance.free()

    print("")
    print("===== MONEY LABEL TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
