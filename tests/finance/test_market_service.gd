extends SceneTree

const MarketService = preload(
    "res://scripts/finance/market_service.gd"
)

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

var passed: int = 0
var failed: int = 0
var price_events: int = 0


func _initialize() -> void:
    var market := MarketService.new(2026)
    var replica := MarketService.new(2026)

    market.price_changed.connect(on_price_changed)

    check(
        market.get_price() == Currency.INITIAL_BTC_PRICE,
        "Initial market price"
    )

    check(
        market.get_history().size() == 145,
        "Initial market history"
    )

    check(
        absf(market.get_change_percent()) <= 0.2501,
        "Initial market variation"
    )

    check(
        market.estimate_balance(184000) == 50119,
        "Initial reward estimate"
    )

    check(
        market.get_formatted_price() == "R$ 272.386,61",
        "Formatted market price"
    )

    var valid_limits := true
    var valid_changes := true
    var deterministic := true
    var changed := false
    var valid_previous := true
    var expected_events: int = 0

    for index in range(10000):
        var previous := market.get_price()
        var current := market.advance_market()

        if current != replica.advance_market():
            deterministic = false

        if current < MarketService.MIN_PRICE:
            valid_limits = false

        if current > MarketService.MAX_PRICE:
            valid_limits = false

        if absf(market.get_change_percent()) > 0.250001:
            valid_changes = false

        if market.get_previous_price() != previous:
            valid_previous = false

        if current != previous:
            changed = true
            expected_events += 1

    check(valid_limits, "Market price limits")
    check(valid_changes, "Maximum market interval variation")
    check(deterministic, "Deterministic market simulation")
    check(changed, "Market price changes over time")
    check(valid_previous, "Previous price tracking")

    check(
        price_events == expected_events,
        "Market change signals"
    )

    check(
        market.get_history().size() == MarketService.HISTORY_LIMIT,
        "Market history limit"
    )

    check(
        market.get_history().back() == market.get_price(),
        "Latest history entry"
    )

    var history := market.get_history()
    history.clear()

    check(
        not market.get_history().is_empty(),
        "Market history encapsulation"
    )

    print("")
    print("===== MARKET SERVICE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func on_price_changed(
    _previous: int,
    _current: int
) -> void:
    price_events += 1


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
