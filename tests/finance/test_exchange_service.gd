extends SceneTree

const ExchangeService = preload(
    "res://scripts/finance/exchange_service.gd"
)

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var exchange := ExchangeService.new()

    var quote := exchange.create_quote(
        184000,
        Currency.INITIAL_BTC_PRICE
    )

    check(not quote.is_empty(), "Valid exchange quote")

    if quote.is_empty():
        quit(1)
        return

    check(
        quote["satoshis"] == 184000,
        "Original Bitcoin amount"
    )

    check(
        quote["price_cents"] == 27238661,
        "Market price preserved"
    )

    check(
        quote["gross_cents"] == 50119,
        "Gross BRL amount"
    )

    check(
        quote["fee_cents"] == 502,
        "Exchange fee rounded correctly"
    )

    check(
        quote["net_cents"] == 49617,
        "Net bank deposit"
    )

    check(
        quote["fee_bps"] == 100,
        "One percent exchange fee"
    )

    var partial := exchange.create_quote(
        92000,
        27200000
    )

    check(
        partial.get("gross_cents", -1) == 25024,
        "Partial Bitcoin conversion"
    )

    check(
        partial.get("net_cents", -1) == 24773,
        "Partial conversion net amount"
    )

    var higher := exchange.create_quote(
        184000,
        30000000
    )

    check(
        higher.get("gross_cents", -1) == 55200,
        "Updated market price"
    )

    check(
        exchange.create_quote(0, 27200000).is_empty(),
        "Zero amount rejected"
    )

    check(
        exchange.create_quote(-1, 27200000).is_empty(),
        "Negative amount rejected"
    )

    check(
        exchange.create_quote(184000, 0).is_empty(),
        "Invalid price rejected"
    )

    check(
        exchange.create_quote(1, 27200000).is_empty(),
        "Insufficient conversion value rejected"
    )

    check(
        exchange.create_quote(
            Currency.MAX_INT,
            27200000
        ).is_empty(),
        "Integer overflow rejected"
    )

    print("")
    print("===== EXCHANGE SERVICE TESTS =====")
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
