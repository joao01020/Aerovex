extends VBoxContainer

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

const ACCENT := Color("#79d5a4")
const MUTED := Color("#8294a6")
const NEGATIVE := Color("#f07878")

var service: Node

var price_label: Label
var available_label: Label
var amount_label: Label
var gross_label: Label
var fee_label: Label
var net_label: Label
var status_label: Label

var amount_slider: HSlider
var convert_button: Button
var conversion_scroll: ScrollContainer
var conversion_footer: VBoxContainer
var convert_highlight: Panel
var tutorial_highlight_enabled := false

var selected_amount: int = 0


func initialize(finance_service: Node) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 4)

    conversion_scroll = ScrollContainer.new()
    conversion_scroll.name = "ConversionScroll"
    conversion_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    conversion_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    conversion_scroll.custom_minimum_size.y = 48
    conversion_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    conversion_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    add_child(conversion_scroll)

    var content := VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 8)
    conversion_scroll.add_child(content)

    content.add_child(make_label("BitExchange", 22))
    content.add_child(HSeparator.new())
    content.add_child(make_label("COTAÇÃO BTC/BRL", 13, MUTED))

    price_label = make_label("", 26, ACCENT)
    content.add_child(price_label)

    available_label = make_label("", 14, MUTED)
    content.add_child(available_label)

    content.add_child(HSeparator.new())

    content.add_child(make_label("Quantidade para converter", 15))

    amount_label = make_label("", 22)
    content.add_child(amount_label)

    amount_slider = HSlider.new()
    amount_slider.min_value = 0
    amount_slider.step = 1
    amount_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    amount_slider.value_changed.connect(on_amount_changed)

    content.add_child(amount_slider)

    var percentages := HBoxContainer.new()
    content.add_child(percentages)

    for percentage in [25, 50, 75, 100]:
        var button := Button.new()

        button.text = "%d%%" % percentage
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

        DesktopTheme.style_button(button)

        button.pressed.connect(
            select_percentage.bind(percentage)
        )

        percentages.add_child(button)

    content.add_child(HSeparator.new())

    gross_label = make_label("", 15)
    fee_label = make_label("", 14, MUTED)
    net_label = make_label("", 26, ACCENT)

    content.add_child(gross_label)
    content.add_child(fee_label)

    # The footer never moves with the scrolling quote.
    add_child(HSeparator.new())

    conversion_footer = VBoxContainer.new()
    conversion_footer.name = "ConversionFooter"
    conversion_footer.add_theme_constant_override("separation", 4)
    add_child(conversion_footer)

    var total := HBoxContainer.new()
    conversion_footer.add_child(total)
    var total_caption := make_label("VALOR LÍQUIDO", 13, MUTED)
    total_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    total_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    total.add_child(total_caption)
    net_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    net_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    total.add_child(net_label)

    convert_button = Button.new()
    convert_button.text = "Converter e transferir ao banco"

    DesktopTheme.style_button(convert_button)

    convert_button.pressed.connect(convert_balance)

    conversion_footer.add_child(convert_button)

    convert_highlight = TutorialHighlight.new()
    convert_highlight.attach_to(convert_button)
    convert_button.visibility_changed.connect(update_conversion_highlight)

    status_label = make_label("", 13, MUTED)
    status_label.hide()
    conversion_footer.add_child(status_label)

    service.exchange_rate_changed.connect(on_price_changed)
    service.get_btc_wallet().changed.connect(refresh)

    refresh()


func on_price_changed(
    _previous: int,
    _current: int
) -> void:
    refresh()


func on_amount_changed(value: float) -> void:
    selected_amount = int(value)
    update_quote()


@warning_ignore("integer_division")
func select_percentage(percentage: int) -> void:
    var balance: int = service.get_balance()

    selected_amount = (
        balance / 100 * percentage
        + (balance % 100) * percentage / 100
    )

    amount_slider.set_value_no_signal(selected_amount)

    update_quote()


func refresh() -> void:
    var balance: int = service.get_balance()

    price_label.text = Currency.format_brl(
        service.get_btc_price()
    )

    available_label.text = (
        "Disponível: " + Currency.format_btc(balance)
    )

    selected_amount = clampi(
        selected_amount,
        0,
        balance
    )

    amount_slider.max_value = balance

    amount_slider.set_value_no_signal(selected_amount)
    amount_slider.editable = balance > 0

    update_quote()


func update_quote() -> void:
    amount_label.text = Currency.format_btc(
        selected_amount
    )

    var quote: Dictionary = service.get_exchange_quote(
        selected_amount
    )

    if quote.is_empty():
        gross_label.text = "Valor bruto: R$ 0,00"
        fee_label.text = "Taxa de conversão: R$ 0,00"
        net_label.text = "R$ 0,00"

        convert_button.disabled = true
        update_conversion_highlight()
        return

    gross_label.text = (
        "Valor bruto: "
        + Currency.format_brl(quote["gross_cents"])
    )

    fee_label.text = (
        "Taxa de conversão (1%): "
        + Currency.format_brl(quote["fee_cents"])
    )

    net_label.text = Currency.format_brl(
        quote["net_cents"]
    )

    convert_button.disabled = (
        selected_amount <= 0
        or selected_amount > service.get_balance()
    )
    update_conversion_highlight()


func convert_balance() -> void:
    if convert_button.disabled:
        return

    var conversion_id := (
        "conversion_" + str(Time.get_ticks_usec())
    )

    var result: Dictionary = service.convert_btc_to_brl(
        conversion_id,
        selected_amount
    )

    status_label.show()

    if result.is_empty():
        status_label.text = "Não foi possível realizar a conversão."
        status_label.modulate = NEGATIVE
        return

    selected_amount = 0

    refresh()

    status_label.text = (
        "Transferência concluída. "
        + Currency.format_brl(result["net_cents"])
        + " creditados na sua conta."
    )

    status_label.modulate = ACCENT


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


func set_tutorial_highlight(enabled: bool) -> void:
    if not is_instance_valid(convert_button):
        return

    tutorial_highlight_enabled = enabled

    if enabled:
        var style := DesktopTheme.panel_style(
            Color("#203e35")
        )

        style.border_color = ACCENT
        style.set_border_width_all(2)

        convert_button.add_theme_stylebox_override(
            "normal",
            style
        )
    else:
        DesktopTheme.style_button(convert_button)

    update_conversion_highlight()


func update_conversion_highlight() -> void:
    if not is_instance_valid(convert_highlight):
        return

    # No looping tween on hidden tabs/windows, or when conversion is invalid.
    convert_highlight.set_active(
        tutorial_highlight_enabled
        and convert_button.is_visible_in_tree()
        and not convert_button.disabled
    )

