extends VBoxContainer

const WalletPanel = preload(
    "res://scripts/computer/applications/finance/wallet_panel.gd"
)

const MarketPanel = preload(
    "res://scripts/computer/applications/finance/market_panel.gd"
)

const ExchangePanel = preload(
    "res://scripts/computer/applications/finance/exchange_panel.gd"
)

const BankPanel = preload(
    "res://scripts/computer/applications/finance/bank_panel.gd"
)

var service: Node
var tabs: TabContainer


func initialize(finance_service: Node) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 8)

    var heading := Label.new()

    heading.text = "Central financeira"

    heading.add_theme_font_size_override(
        "font_size", 20
    )

    add_child(heading)
    add_child(HSeparator.new())

    tabs = TabContainer.new()

    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_child(tabs)

    add_panel("Carteira", WalletPanel.new())
    add_panel("Mercado", MarketPanel.new())
    add_panel("Corretora", ExchangePanel.new())
    add_panel("Banco", BankPanel.new())

    tabs.current_tab = 0

    configure_tutorial_guidance()


func add_panel(title: String, panel: Control) -> void:
    panel.name = title

    tabs.add_child(panel)

    panel.call("initialize", service)

    tabs.set_tab_title(
        tabs.get_tab_count() - 1,
        title
    )


func get_current_section() -> String:
    if not is_instance_valid(tabs):
        return ""

    match tabs.current_tab:
        0:
            return "wallet"
        1:
            return "market"
        2:
            return "exchange"
        3:
            return "bank"

    return ""


func configure_tutorial_guidance() -> void:
    var tutorial = get_tree().get_first_node_in_group(
        "tutorial_service"
    )

    if not is_instance_valid(tutorial):
        return

    tutorial.step_changed.connect(update_tutorial_guidance)

    update_tutorial_guidance(
        tutorial.get_current_step()
    )


func update_tutorial_guidance(step: int) -> void:
    var tutorial = get_tree().get_first_node_in_group(
        "tutorial_service"
    )

    if not is_instance_valid(tutorial):
        return

    var tab_bar := tabs.get_tab_bar()

    for index in range(tabs.get_tab_count()):
        tab_bar.set_tab_title(
            index,
            ["Carteira", "Mercado", "Corretora", "Banco"][index]
        )

    var target: int = -1

    match step:
        tutorial.Step.CHECK_PAYMENT:
            target = 0

        tutorial.Step.CHECK_MARKET:
            target = 1

        tutorial.Step.OPEN_EXCHANGE:
            target = 2

        tutorial.Step.CONVERT_BITCOIN:
            target = 2

        tutorial.Step.CHECK_BANK:
            target = 3

    if target >= 0:
        tab_bar.set_tab_title(
            target,
            "» " + tab_bar.get_tab_title(target)
        )

    var exchange_panel = tabs.get_tab_control(2)

    if is_instance_valid(exchange_panel):
        exchange_panel.set_tutorial_highlight(
            step == tutorial.Step.CONVERT_BITCOIN
        )
