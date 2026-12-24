extends Node

const ExchangeService = preload(
    "res://scripts/finance/exchange_service.gd"
)

signal conversion_completed(information: Dictionary)

var exchange := ExchangeService.new()
var _conversion_history: Array[Dictionary] = []
var _conversion_ids: Dictionary = {}
var _conversion_in_progress: bool = false

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

signal exchange_rate_changed(
    previous_price: int,
    current_price: int
)

const MarketService = preload(
    "res://scripts/finance/market_service.gd"
)

const MarketClock = preload(
    "res://scripts/finance/market_clock.gd"
)

var market := MarketService.new()
var market_clock := MarketClock.new(market)

const Wallet = preload(
    "res://scripts/finance/wallet.gd"
)

signal payment_received(
    mission_id: String,
    amount: int
)

var wallet := Wallet.new()
var bank_wallet := Wallet.new()


func get_wallet() -> Wallet:
    return wallet


func get_balance() -> int:
    return wallet.get_balance()


func get_transactions() -> Array[Dictionary]:
    return wallet.get_transactions()


func reward_mission(
    mission_id: String,
    amount: int,
    title: String
) -> bool:
    if mission_id.strip_edges().is_empty():
        return false

    var transaction_id := "mission:" + mission_id

    if not wallet.deposit(
        transaction_id,
        amount,
        title
    ):
        return false

    payment_received.emit(mission_id, amount)

    print(
        "[Finance] Mission reward: ",
        format_btc(amount),
        " | Balance: ",
        format_btc(wallet.get_balance())
    )

    return true


func has_received_reward(mission_id: String) -> bool:
    return wallet.has_transaction(
        "mission:" + mission_id
    )


func get_market() -> MarketService:
    return market


func get_btc_price() -> int:
    return market.get_price()


func advance_market_time(seconds: float) -> int:
    return market_clock.advance_time(seconds)


func get_market_update_count() -> int:
    return market_clock.get_total_updates()


func _ready() -> void:
    var atmosphere = get_node_or_null("../Atmosphere")

    if is_instance_valid(atmosphere):
        atmosphere.world_time_advanced.connect(
            advance_market_time
        )

    market.price_changed.connect(on_market_price_changed)

    print(
        "[Market] Initial BTC price: ",
        market.get_formatted_price()
    )


func on_market_price_changed(
    previous: int,
    current: int
) -> void:
    exchange_rate_changed.emit(previous, current)

    print(
        "[Market] BTC: ",
        market.get_formatted_price(),
        " | Change: %.2f%%" % market.get_change_percent()
    )


func format_btc(satoshis: int) -> String:
    return Currency.format_btc(satoshis)


func format_brl(cents: int) -> String:
    return Currency.format_brl(cents)


func estimate_brl(satoshis: int) -> int:
    return market.estimate_balance(satoshis)


func format_btc_estimate(satoshis: int) -> String:
    return Currency.format_estimate(
        satoshis,
        get_btc_price()
    )


func format_reward(satoshis: int) -> String:
    return (
        format_btc(satoshis)
        + "\n"
        + format_btc_estimate(satoshis)
    )


func get_btc_wallet() -> Wallet:
    return wallet


func get_bank_wallet() -> Wallet:
    return bank_wallet


func get_bank_balance() -> int:
    return bank_wallet.get_balance()


func get_exchange_quote(satoshis: int) -> Dictionary:
    return exchange.create_quote(
        satoshis,
        get_btc_price()
    )


func get_conversion_history() -> Array[Dictionary]:
    return _conversion_history.duplicate(true)


func convert_btc_to_brl(
    conversion_id: String,
    satoshis: int
) -> Dictionary:
    if _conversion_in_progress:
        return {}

    if conversion_id.strip_edges().is_empty():
        return {}

    if _conversion_ids.has(conversion_id):
        return {}

    if not wallet.can_afford(satoshis):
        return {}

    var quote := get_exchange_quote(satoshis)

    if quote.is_empty():
        return {}

    var net: int = quote["net_cents"]

    var transaction_id := "exchange:" + conversion_id
    var description := "Conversao BTC/BRL"

    if not wallet.is_valid_transaction(
        transaction_id,
        satoshis,
        description
    ):
        return {}

    if not bank_wallet.is_valid_transaction(
        transaction_id,
        net,
        description
    ):
        return {}

    if net > Currency.MAX_INT - bank_wallet.get_balance():
        return {}

    if wallet.is_batch_active() or bank_wallet.is_batch_active():
        return {}

    _conversion_in_progress = true

    wallet.begin_batch()
    bank_wallet.begin_batch()

    # Both operations have been validated.
    # No callbacks are emitted between the mutations.
    var debited := wallet.withdraw(
        transaction_id,
        satoshis,
        description
    )

    var credited := false

    if debited:
        credited = bank_wallet.deposit(
            transaction_id,
            net,
            description
        )

    if not debited or not credited:
        push_error("[Exchange] Unexpected transaction failure.")

        wallet.end_batch()
        bank_wallet.end_batch()

        _conversion_in_progress = false
        return {}

    quote["id"] = conversion_id
    quote["btc_balance_after"] = wallet.get_balance()
    quote["bank_balance_after"] = bank_wallet.get_balance()

    _conversion_ids[conversion_id] = true
    _conversion_history.append(quote.duplicate(true))

    wallet.end_batch()
    bank_wallet.end_batch()

    conversion_completed.emit(quote.duplicate(true))

    _conversion_in_progress = false

    print(
        "[Exchange] Converted ",
        format_btc(satoshis),
        " | Bank credit: ",
        format_brl(net)
    )

    return quote
