extends VBoxContainer

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

const MarketChart = preload(
    "res://scripts/computer/applications/finance/market_chart.gd"
)

const ACCENT := Color("#79d5a4")
const MUTED := Color("#8294a6")
const NEGATIVE := Color("#f07878")

var service: Node

var price_label: Label
var change_label: Label
var high_label: Label
var low_label: Label
var chart: MarketChart


func initialize(finance_service: Node) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 10)

    add_child(make_label("Mercado BTC/BRL", 22))
    add_child(HSeparator.new())

    add_child(
        make_label("COTAÇÃO ATUAL", 13, MUTED)
    )

    price_label = make_label("", 30, ACCENT)
    add_child(price_label)

    change_label = make_label("", 15)
    add_child(change_label)

    chart = MarketChart.new()
    chart.size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_child(chart)

    var statistics := HBoxContainer.new()
    add_child(statistics)

    high_label = make_label("", 14, ACCENT)
    high_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    low_label = make_label("", 14, NEGATIVE)
    low_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    statistics.add_child(high_label)
    statistics.add_child(low_label)

    add_child(
        make_label(
            "Mercado simulado. Atualização a cada 10 minutos virtuais.",
            12,
            MUTED
        )
    )

    service.exchange_rate_changed.connect(on_price_changed)

    refresh()


func on_price_changed(
    _previous: int,
    _current: int
) -> void:
    refresh()


func refresh() -> void:
    var market = service.get_market()

    price_label.text = Currency.format_brl(
        market.get_price()
    )

    var change: float = market.get_change_percent()

    change_label.text = (
        "%+.2f%% na última atualização" % change
    )

    change_label.modulate = (
        ACCENT if change >= 0.0 else NEGATIVE
    )

    var values: Array[int] = market.get_history()

    chart.set_prices(values)

    if not values.is_empty():
        high_label.text = (
            "Máxima: "
            + Currency.format_brl(int(values.max()))
        )

        low_label.text = (
            "Mínima: "
            + Currency.format_brl(int(values.min()))
        )


func make_label(
    value: String,
    font_size: int,
    color: Color = Color.WHITE
) -> Label:
    var label := Label.new()

    label.text = value
    label.modulate = color
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label
