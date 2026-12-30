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

const DesktopTheme = preload("res://scripts/computer/desktop_theme.gd")

var service: Node
var tabs: TabContainer
var guidance_panel: PanelContainer
var guidance_label: Label
var tutorial_service: Node


func initialize(finance_service: Node) -> void:
    service = finance_service

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 4)

    var heading := Label.new()

    heading.text = "Central financeira"

    heading.add_theme_font_size_override(
        "font_size", 20
    )

    add_child(heading)
    add_child(HSeparator.new())

    # Guidance occupies layout space instead of covering controls.
    guidance_panel = PanelContainer.new()
    guidance_panel.name = "FinancialGuidance"
    var guide_style := DesktopTheme.panel_style(Color("#101722"), 8)
    guide_style.content_margin_top = 4
    guide_style.content_margin_bottom = 4
    guidance_panel.add_theme_stylebox_override("panel", guide_style)
    add_child(guidance_panel)

    guidance_label = Label.new()
    guidance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    guidance_label.add_theme_font_size_override("font_size", 13)
    guidance_label.modulate = Color("#7fffd0")
    guidance_panel.add_child(guidance_label)
    guidance_panel.hide()
    set_process_input(false)

    tabs = TabContainer.new()
    tabs.use_hidden_tabs_for_min_size = false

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
    # The exchange owns its own scrolling body and fixed footer.
    # Other tabs scroll as a single surface so they cannot enlarge the window.
    if title == "Corretora":
        panel.name = title
        tabs.add_child(panel)
    else:
        var scroll := ScrollContainer.new()
        scroll.name = title
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
        scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        tabs.add_child(scroll)
        scroll.add_child(panel)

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

    tutorial_service = tutorial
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

    if tutorial.is_mission_guidance_hidden():
        step = -1

    var show_guidance: bool = step >= tutorial.Step.CHECK_PAYMENT and step <= tutorial.Step.CHECK_BANK
    if show_guidance:
        var instruction: Dictionary = tutorial.get_instruction()
        guidance_label.text = "%s\n%s  •  F2: Pular tutorial" % [
            instruction.get("title", ""),
            instruction.get("description", "")
        ]
    guidance_panel.visible = show_guidance
    set_process_input(show_guidance)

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


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or not guidance_panel.is_visible_in_tree():
        return
    if not is_instance_valid(tutorial_service):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.physical_keycode == KEY_F2:
            tutorial_service.skip_mission_guidance()
            get_viewport().set_input_as_handled()

