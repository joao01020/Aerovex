extends SceneTree

const MarketService = preload(
    "res://scripts/finance/market_service.gd"
)

const MarketClock = preload(
    "res://scripts/finance/market_clock.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var market := MarketService.new(2026)
    var clock := MarketClock.new(market)

    check(
        clock.get_total_updates() == 0,
        "Initial update count"
    )

    check(
        clock.advance_time(300.0) == 0,
        "Partial interval"
    )

    check(
        clock.get_remaining_seconds() == 300.0,
        "Remaining interval"
    )

    check(
        clock.advance_time(300.0) == 1,
        "Complete market interval"
    )

    check(
        clock.get_total_updates() == 1,
        "First market update"
    )

    check(
        clock.advance_time(1800.0) == 3,
        "Multiple market intervals"
    )

    check(
        clock.advance_time(900.0) == 1,
        "Partial interval preserved"
    )

    check(
        clock.get_remaining_seconds() == 300.0,
        "Remaining time preserved"
    )

    check(
        clock.advance_time(0.0) == 0,
        "Zero time ignored"
    )

    check(
        clock.advance_time(-600.0) == 0,
        "Negative time rejected"
    )

    check(
        clock.advance_time(INF) == 0,
        "Infinite time rejected"
    )

    check(
        clock.advance_time(NAN) == 0,
        "Invalid time rejected"
    )

    check(
        clock.advance_time(86400.0) == 144,
        "Full virtual day simulation"
    )

    check(
        clock.get_total_updates() == 149,
        "Total market updates"
    )

    check(
        market.get_history().size() == 294,
        "Market history synchronized"
    )

    print("")
    print("===== MARKET CLOCK TESTS =====")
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
