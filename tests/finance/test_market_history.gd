extends SceneTree

const MarketService = preload(
    "res://scripts/finance/market_service.gd"
)

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var market := MarketService.new(2026)
    var replica := MarketService.new(2026)

    var history := market.get_history()

    check(
        history.size() == 145,
        "Initial 24-hour market history"
    )

    check(
        history.back() == Currency.INITIAL_BTC_PRICE,
        "Initial market price preserved"
    )

    check(
        history.min() != history.max(),
        "Historical price fluctuations"
    )

    check(
        history == replica.get_history(),
        "Deterministic historical data"
    )

    check(
        history.min() >= MarketService.MIN_PRICE,
        "Historical minimum respected"
    )

    check(
        history.max() <= MarketService.MAX_PRICE,
        "Historical maximum respected"
    )

    var valid_changes := true

    for index in range(1, history.size()):
        var change := absf(
            float(history[index] - history[index - 1])
            / float(history[index - 1])
            * 100.0
        )

        if change > 0.2501:
            valid_changes = false

    check(
        valid_changes,
        "Historical volatility respected"
    )

    check(
        market.get_previous_price() == history[143],
        "Previous historical price synchronized"
    )

    market.advance_market()

    check(
        market.get_history().size() == 146,
        "Live market extends historical data"
    )

    check(
        market.get_history().back() == market.get_price(),
        "Latest market price synchronized"
    )

    print("")
    print("===== MARKET HISTORY TESTS =====")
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
