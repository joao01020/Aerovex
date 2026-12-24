extends Label

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

var _finance: Node
var _amount: int = 0
var _prefix: String = ""
var _show_btc: bool = true
var _show_estimate: bool = true


func configure(
    finance: Node,
    amount: int,
    prefix: String = "",
    show_btc: bool = true,
    show_estimate: bool = true
) -> void:
    disconnect_market()

    _finance = finance
    _amount = amount
    _prefix = prefix
    _show_btc = show_btc
    _show_estimate = show_estimate

    if is_instance_valid(_finance):
        _finance.connect(
            "exchange_rate_changed",
            on_exchange_rate_changed
        )

    refresh()


func set_amount(amount: int) -> void:
    _amount = amount
    refresh()


func refresh() -> void:
    var price: int = Currency.INITIAL_BTC_PRICE

    if is_instance_valid(_finance):
        price = _finance.get_btc_price()

    var parts := PackedStringArray()

    if _show_btc:
        parts.append(
            Currency.format_btc(_amount)
        )

    if _show_estimate:
        parts.append(
            Currency.format_estimate(
                _amount,
                price
            )
        )

    text = _prefix + "\n".join(parts)


func on_exchange_rate_changed(
    _previous: int,
    _current: int
) -> void:
    refresh()


func disconnect_market() -> void:
    if not is_instance_valid(_finance):
        return

    if _finance.is_connected(
        "exchange_rate_changed",
        on_exchange_rate_changed
    ):
        _finance.disconnect(
            "exchange_rate_changed",
            on_exchange_rate_changed
        )


func _exit_tree() -> void:
    disconnect_market()
