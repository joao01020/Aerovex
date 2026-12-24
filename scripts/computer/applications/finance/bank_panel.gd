extends VBoxContainer

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

const Transaction = preload(
    "res://scripts/finance/transaction.gd"
)

const ACCENT := Color("#79d5a4")
const MUTED := Color("#8294a6")
const EXPENSE := Color("#ffb347")

var service: Node
var balance_label: Label
var history: VBoxContainer


func initialize(finance_service: Node) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 10)

    add_child(make_label("Conta bancária", 22))
    add_child(HSeparator.new())

    add_child(
        make_label("SALDO EM CONTA", 13, MUTED)
    )

    balance_label = make_label("", 30, ACCENT)
    add_child(balance_label)

    add_child(
        make_label(
            "Disponivel para compras e pagamentos.",
            13,
            MUTED
        )
    )

    add_child(HSeparator.new())

    add_child(make_label("Extrato bancario", 17))

    var scroll := ScrollContainer.new()

    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    add_child(scroll)

    history = VBoxContainer.new()
    history.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    scroll.add_child(history)

    service.get_bank_wallet().changed.connect(refresh)

    refresh()


func refresh() -> void:
    balance_label.text = Currency.format_brl(
        service.get_bank_balance()
    )

    for child in history.get_children():
        history.remove_child(child)
        child.queue_free()

    var transactions: Array[Dictionary] = (
        service.get_bank_wallet().get_transactions()
    )

    if transactions.is_empty():
        history.add_child(
            make_label(
                "Nenhuma movimentacao registrada.",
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
        make_label(str(transaction["description"]), 15)
    )

    information.add_child(
        make_label(
            "Credito" if credit else "Debito",
            12,
            MUTED
        )
    )

    var prefix := "+" if credit else "-"

    row.add_child(
        make_label(
            prefix + Currency.format_brl(
                int(transaction["amount"])
            ),
            16,
            ACCENT if credit else EXPENSE
        )
    )

    history.add_child(HSeparator.new())


func make_label(
    value: String,
    font_size: int,
    color: Color = Color.WHITE
) -> Label:
    var label := Label.new()

    label.text = value
    label.modulate = color
    label.add_theme_font_size_override("font_size", font_size)

    return label
