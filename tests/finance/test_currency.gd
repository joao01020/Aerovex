extends SceneTree

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    check(
        Currency.format_btc(0) == "0.00000000 BTC",
        "Empty Bitcoin balance"
    )

    check(
        Currency.format_btc(1) == "0.00000001 BTC",
        "Single satoshi"
    )

    check(
        Currency.format_btc(184000) == "0.00184000 BTC",
        "Mission reward formatting"
    )

    check(
        Currency.format_btc(100000000) == "1.00000000 BTC",
        "One Bitcoin"
    )

    check(
        Currency.format_brl(0) == "R$ 0,00",
        "Empty bank balance"
    )

    check(
        Currency.format_brl(50048) == "R$ 500,48",
        "Brazilian currency formatting"
    )

    check(
        Currency.format_brl(27200000) == "R$ 272.000,00",
        "Bitcoin price formatting"
    )

    check(
        Currency.btc_to_brl(184000, 27200000) == 50048,
        "Mission reward conversion"
    )

    check(
        Currency.btc_to_brl(100000000, 27200000) == 27200000,
        "One Bitcoin conversion"
    )

    check(
        Currency.btc_to_brl(0, 27200000) == 0,
        "Zero balance conversion"
    )

    check(
        Currency.btc_to_brl(-1, 27200000) == -1,
        "Negative balance rejected"
    )

    check(
        Currency.btc_to_brl(184000, 0) == -1,
        "Invalid market price rejected"
    )

    check(
        Currency.btc_to_brl(Currency.MAX_INT, 27200000) == -1,
        "Integer overflow prevented"
    )

    check(
        Currency.format_estimate(184000, 27200000)
            == "≈ R$ 500,48",
        "Estimated reward formatting"
    )

    print("")
    print("===== CURRENCY TESTS =====")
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
