extends RefCounted

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

signal price_changed(
    previous_price: int,
    current_price: int
)

const MIN_PRICE: int = 20000000
const MAX_PRICE: int = 40000000

const MAX_CHANGE_BPS: int = 25
const BASIS_POINTS: int = 10000

const HISTORY_LIMIT: int = 1008
const INITIAL_HISTORY_INTERVALS: int = 144

var _price: int = Currency.INITIAL_BTC_PRICE
var _previous_price: int = Currency.INITIAL_BTC_PRICE

var _history: Array[int] = []
var _rng := RandomNumberGenerator.new()


func _init(market_seed: int = 2026) -> void:
    _rng.seed = market_seed
    generate_initial_history(market_seed)


func get_price() -> int:
    return _price


func get_previous_price() -> int:
    return _previous_price


func get_history() -> Array[int]:
    return _history.duplicate()


func get_change_percent() -> float:
    return (
        float(_price - _previous_price)
        / float(_previous_price)
        * 100.0
    )


func get_formatted_price() -> String:
    return Currency.format_brl(_price)


func estimate_balance(satoshis: int) -> int:
    return Currency.btc_to_brl(
        satoshis,
        _price
    )


@warning_ignore("integer_division")
func advance_market() -> int:
    var change_bps := _rng.randi_range(
        -MAX_CHANGE_BPS,
        MAX_CHANGE_BPS
    )

    var adjustment: int = (
        _price * change_bps
    ) / BASIS_POINTS

    _previous_price = _price

    _price = clampi(
        _price + adjustment,
        MIN_PRICE,
        MAX_PRICE
    )

    _history.append(_price)

    if _history.size() > HISTORY_LIMIT:
        _history.pop_front()

    if _previous_price != _price:
        price_changed.emit(
            _previous_price,
            _price
        )

    return _price


@warning_ignore("integer_division")
func generate_initial_history(market_seed: int) -> void:
    var history_rng := RandomNumberGenerator.new()
    history_rng.seed = market_seed + 1

    _history.clear()

    var historical_price: int = _price

    _history.append(historical_price)

    for index in range(INITIAL_HISTORY_INTERVALS):
        var change_bps := history_rng.randi_range(
            -MAX_CHANGE_BPS,
            MAX_CHANGE_BPS
        )

        historical_price = clampi(
            historical_price * BASIS_POINTS
                / (BASIS_POINTS + change_bps),
            MIN_PRICE,
            MAX_PRICE
        )

        _history.append(historical_price)

    _history.reverse()

    _previous_price = _history[_history.size() - 2]
