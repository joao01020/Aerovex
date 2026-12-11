extends VBoxContainer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const ContractInbox = preload(
    "res://scripts/missions/contract_inbox.gd"
)

var inbox: ContractInbox

var message_list: VBoxContainer
var message_buttons: ButtonGroup = ButtonGroup.new()
var details: VBoxContainer
var status_label: Label
var pending_label: Label

var selected_id: String = ""


func initialize(contract_inbox: ContractInbox) -> void:
    inbox = contract_inbox

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 12)

    var header := HBoxContainer.new()
    add_child(header)

    var heading := make_label("Caixa de entrada", 20)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    header.add_child(heading)

    pending_label = make_label("", 13)
    pending_label.modulate = Color("#8bbdf1")
    pending_label.custom_minimum_size.x = 110
    pending_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

    header.add_child(pending_label)

    add_child(HSeparator.new())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 12)

    add_child(body)

    var sidebar := PanelContainer.new()
    sidebar.custom_minimum_size.x = 210
    sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL

    sidebar.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#111925"), 8)
    )

    body.add_child(sidebar)

    var sidebar_layout := VBoxContainer.new()
    sidebar_layout.add_theme_constant_override("separation", 10)
    sidebar.add_child(sidebar_layout)

    var sidebar_heading := make_label("PROPOSTAS", 12)
    sidebar_heading.modulate = Color("#8294a6")
    sidebar_layout.add_child(sidebar_heading)

    var list_scroll := ScrollContainer.new()
    list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    list_scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    sidebar_layout.add_child(list_scroll)

    message_list = VBoxContainer.new()
    message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    message_list.add_theme_constant_override("separation", 8)

    list_scroll.add_child(message_list)

    var reading_panel := PanelContainer.new()
    reading_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    reading_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    reading_panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#192432"), 8)
    )

    body.add_child(reading_panel)

    var scroll := ScrollContainer.new()

    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

    scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    reading_panel.add_child(scroll)

    details = VBoxContainer.new()
    details.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    details.add_theme_constant_override(
        "separation", 10
    )

    scroll.add_child(details)

    add_child(HSeparator.new())

    status_label = make_label("", 13)
    status_label.modulate = Color("#8294a6")
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    add_child(status_label)

    inbox.changed.connect(refresh)

    refresh()


func make_label(
    value: String,
    font_size: int = 14
) -> Label:
    var label := Label.new()

    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_OFF
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func make_button(
    label: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = label

    DesktopTheme.style_button(button)

    button.pressed.connect(action)

    return button


func get_state_label(state: int) -> String:
    match state:
        ContractInbox.OfferState.PENDING:
            return "Aguardando resposta"

        ContractInbox.OfferState.ACCEPTED:
            return "Aceita"

        ContractInbox.OfferState.DECLINED:
            return "Recusada"

        _:
            return "Desconhecida"


func refresh() -> void:
    for child in message_list.get_children():
        message_list.remove_child(child)
        child.queue_free()

    var offers := inbox.get_all_offers()

    if inbox.get_offer(selected_id).is_empty():
        selected_id = ""

        if not offers.is_empty():
            selected_id = str(offers[0]["id"])

    message_buttons = ButtonGroup.new()

    for offer in offers:
        create_message_card(offer)

    var pending: int = inbox.get_pending_count()

    pending_label.text = (
        "%d pendente" % pending
        if pending == 1
        else "%d pendentes" % pending
    )

    status_label.text = (
        "%d mensagem" % offers.size()
        if offers.size() == 1
        else "%d mensagens" % offers.size()
    )

    render_message()


func create_message_card(offer: Dictionary) -> void:
    var id: String = str(offer["id"])
    var state: int = int(offer["state"])

    var card := Button.new()

    card.text = (
        str(offer["contractor"])
        + "\\n"
        + str(offer["title"])
        + "\\n"
        + get_state_label(state)
    )

    card.alignment = HORIZONTAL_ALIGNMENT_LEFT
    card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    card.custom_minimum_size.y = 88
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    card.toggle_mode = true
    card.button_group = message_buttons

    card.add_theme_font_size_override("font_size", 13)

    DesktopTheme.style_button(card)

    var normal := DesktopTheme.panel_style(
        Color("#192432"), 8
    )

    var selected := DesktopTheme.panel_style(
        Color("#263b4d"), 8
    )

    selected.border_color = Color("#6288a8")

    card.add_theme_stylebox_override("normal", normal)
    card.add_theme_stylebox_override("pressed", selected)
    card.add_theme_stylebox_override("hover_pressed", selected)

    var state_color := Color("#8bbdf1")

    match state:
        ContractInbox.OfferState.ACCEPTED:
            state_color = Color("#79d5a4")

        ContractInbox.OfferState.DECLINED:
            state_color = Color("#f07878")

    card.add_theme_color_override("font_color", state_color)
    card.add_theme_color_override("font_pressed_color", state_color)
    card.add_theme_color_override("font_hover_color", state_color)

    card.button_pressed = id == selected_id

    card.pressed.connect(select_message.bind(id))

    message_list.add_child(card)


func select_message(id: String) -> void:
    selected_id = id
    render_message()


func render_message() -> void:
    for child in details.get_children():
        details.remove_child(child)
        child.queue_free()

    var offer := inbox.get_offer(selected_id)

    if offer.is_empty():
        details.add_child(
            make_label("Nenhuma mensagem recebida.")
        )

        return

    var category := make_label(
        "PROPOSTA DE TRABALHO", 12
    )

    category.modulate = Color("#8bbdf1")

    details.add_child(category)

    var title := make_label(str(offer["title"]), 23)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    details.add_child(title)

    var sender := make_label(
        "Remetente: " + str(offer["contractor"])
    )

    sender.modulate = Color("#8294a6")

    details.add_child(sender)

    details.add_child(HSeparator.new())

    var description := make_label(
        str(offer["description"]), 14
    )

    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description.add_theme_constant_override("line_spacing", 5)

    details.add_child(description)

    details.add_child(HSeparator.new())

    var reward_panel := PanelContainer.new()

    reward_panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#14251f"), 8)
    )

    details.add_child(reward_panel)

    var reward_layout := VBoxContainer.new()
    reward_panel.add_child(reward_layout)

    var reward_heading := make_label(
        "RECOMPENSA OFERECIDA", 12
    )

    reward_heading.modulate = Color("#8294a6")
    reward_layout.add_child(reward_heading)

    var reward := make_label(
        "$ %d,00" % offer["reward"], 24
    )

    reward.modulate = Color("#79d5a4")

    reward_layout.add_child(reward)

    render_actions(offer)


func render_actions(offer: Dictionary) -> void:
    var id: String = offer["id"]

    match offer["state"]:
        ContractInbox.OfferState.PENDING:
            var actions := HBoxContainer.new()

            actions.add_theme_constant_override(
                "separation", 8
            )

            details.add_child(actions)

            var accept := make_button(
                "Aceitar",
                accept_offer.bind(id)
            )

            accept.add_theme_color_override(
                "font_color", Color("#79d5a4")
            )

            accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            actions.add_child(accept)

            var decline := make_button(
                "Recusar",
                decline_offer.bind(id)
            )

            decline.add_theme_color_override(
                "font_color", Color("#f07878")
            )

            decline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            actions.add_child(decline)

        ContractInbox.OfferState.ACCEPTED:
            var accepted := make_label(
                "Proposta aceita.", 16
            )

            accepted.modulate = Color("#79d5a4")

            details.add_child(accepted)

            var guidance := make_label(
                "Acesse Contratos para consultar "
                + "os objetivos da missão.", 13
            )

            guidance.autowrap_mode = (
                TextServer.AUTOWRAP_WORD_SMART
            )

            guidance.modulate = Color("#8294a6")

            details.add_child(guidance)

        ContractInbox.OfferState.DECLINED:
            var declined := make_label(
                "Proposta recusada.", 16
            )

            declined.modulate = Color("#f07878")

            details.add_child(declined)

            details.add_child(
                make_label("Esta proposta foi arquivada.")
            )


func accept_offer(id: String) -> void:
    if inbox.accept_offer(id):
        status_label.text = "Proposta aceita com sucesso."
    else:
        status_label.text = (
            "Não foi possível aceitar a proposta. "
            + "Verifique se existe um contrato ativo."
        )


func decline_offer(id: String) -> void:
    if inbox.decline_offer(id):
        status_label.text = "Proposta recusada."
    else:
        status_label.text = (
            "Não foi possível recusar a proposta."
        )
