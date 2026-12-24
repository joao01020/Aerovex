extends VBoxContainer

const MoneyLabel = preload(
    "res://scripts/finance/money_label.gd"
)

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const Transaction = preload(
    "res://scripts/finance/transaction.gd"
)

const ACCENT := Color("#79d5a4")
const MUTED := Color("#8294a6")
const EXPENSE := Color("#ffb347")

var service

var balance_label: MoneyLabel
var income_label: Label
var expense_label: Label
var history: VBoxContainer


func initialize(finance_service) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 10)

    var heading := make_label("Minha carteira", 20)
    add_child(heading)

    add_child(HSeparator.new())

    var balance_panel := VBoxContainer.new()
    add_child(balance_panel)

    balance_panel.add_child(
        make_label("CARTEIRA BITCOIN", 13, MUTED)
    )

    balance_label = MoneyLabel.new()

    balance_label.add_theme_font_size_override(
        "font_size", 28
    )

    balance_label.modulate = ACCENT

    balance_label.configure(
        service,
        service.get_balance()
    )
    balance_panel.add_child(balance_label)

    var summary := HBoxContainer.new()
    summary.add_theme_constant_override("separation", 16)
    add_child(summary)

    var income := VBoxContainer.new()
    income.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary.add_child(income)

    income.add_child(
        make_label("Total recebido", 13, MUTED)
    )

    income_label = make_label("0.00000000 BTC", 20, ACCENT)
    income.add_child(income_label)

    var expenses := VBoxContainer.new()
    expenses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary.add_child(expenses)

    expenses.add_child(
        make_label("Total gasto", 13, MUTED)
    )

    expense_label = make_label("0.00000000 BTC", 20)
    expenses.add_child(expense_label)

    add_child(HSeparator.new())

    add_child(
        make_label("Histórico de transações", 17)
    )

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    add_child(scroll)

    history = VBoxContainer.new()
    history.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    scroll.add_child(history)

    service.get_wallet().changed.connect(refresh)

    refresh()


func make_label(
    text: String,
    font_size: int,
    color: Color = Color.WHITE
) -> Label:
    var label := Label.new()

    label.text = text
    label.modulate = color

    label.add_theme_font_size_override(
        "font_size",
        font_size
    )

    return label


func format_money(amount: int) -> String:
    return Currency.format_btc(amount)


func refresh() -> void:
    balance_label.set_amount(
        service.get_balance()
    )

    for child in history.get_children():
        history.remove_child(child)
        child.queue_free()

    var transactions: Array[Dictionary] = (
        service.get_transactions()
    )

    var total_income: int = 0
    var total_expense: int = 0

    for transaction in transactions:
        if transaction["type"] == Transaction.Type.CREDIT:
            total_income += int(transaction["amount"])
        else:
            total_expense += int(transaction["amount"])

    income_label.text = format_money(total_income)
    expense_label.text = format_money(total_expense)

    if transactions.is_empty():
        history.add_child(
            make_label(
                "Nenhuma movimentação registrada.",
                14,
                MUTED
            )
        )

        return

    transactions.reverse()

    for transaction in transactions:
        render_transaction(transaction)


func render_transaction(transaction: Dictionary) -> void:
    var row := HBoxContainer.new()
    history.add_child(row)

    var credit: bool = (
        transaction["type"] == Transaction.Type.CREDIT
    )

    var information := VBoxContainer.new()

    information.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    row.add_child(information)

    information.add_child(
        make_label(
            str(transaction["description"]),
            15
        )
    )

    information.add_child(
        make_label(
            "Recebimento" if credit else "Pagamento",
            12,
            MUTED
        )
    )

    var prefix := "+" if credit else "-"

    row.add_child(
        make_label(
            prefix + format_money(
                int(transaction["amount"])
            ),
            16,
            ACCENT if credit else EXPENSE
        )
    )

    history.add_child(HSeparator.new())
