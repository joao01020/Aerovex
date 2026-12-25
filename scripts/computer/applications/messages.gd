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

const ContractInbox = preload(
    "res://scripts/missions/contract_inbox.gd"
)

const MessageService = preload(
    "res://scripts/computer/messaging/message_service.gd"
)

const INVESTIGATION_MESSAGE_ID: String = (
    "mission-03:anonymous-message"
)

signal virtual_link_requested(address: String)

var message_service: MessageService
var inbox: ContractInbox

var message_list: VBoxContainer
var message_buttons: ButtonGroup = ButtonGroup.new()
var details: VBoxContainer
var status_label: Label
var pending_label: Label

var selected_id: String = ""


var authentication_guidance_active: bool = false


func initialize(
    contract_inbox: ContractInbox,
    messages: MessageService = null
) -> void:
    message_service = messages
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

    var sidebar_heading := make_label("MENSAGENS", 12)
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

    if message_service != null:
        message_service.changed.connect(refresh)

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
    var messages: Array[Dictionary] = []

    if message_service != null:
        messages = message_service.get_all_messages()

    var selected_message_exists: bool = (
        message_service != null
        and not message_service.get_message(selected_id).is_empty()
    )

    if (
        not selected_message_exists
        and inbox.get_offer(selected_id).is_empty()
    ):
        selected_id = ""

        if not has_unread_investigation_message():
            if not offers.is_empty():
                selected_id = str(offers[0]["id"])
            elif not messages.is_empty():
                selected_id = str(messages.back()["id"])

    message_buttons = ButtonGroup.new()

    messages.reverse()

    for message in messages:
        create_received_message_card(message)

    for offer in offers:
        create_message_card(offer)

    var pending: int = inbox.get_pending_count()

    if message_service != null:
        pending += message_service.get_unread_count()

    pending_label.text = "%d pendente(s)" % pending

    status_label.text = "%d mensagem(ns)" % (
        offers.size() + messages.size()
    )

    render_message()


func create_message_card(offer: Dictionary) -> void:
    var id: String = str(offer["id"])
    var state: int = int(offer["state"])

    var card := Button.new()

    card.text = (
        str(offer["contractor"])
        + "\n"
        + str(offer["title"])
        + "\n"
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

    if message_service != null:
        if message_service.mark_as_read(id):
            return

    if authentication_guidance_active:
        refresh()
        return

    render_message()


func render_message() -> void:
    for child in details.get_children():
        details.remove_child(child)
        child.queue_free()

    if selected_id.is_empty() and has_unread_investigation_message():
        var guidance := make_label(
            "Selecione a nova mensagem para continuar.", 16
        )

        guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        guidance.modulate = Color("#94a3b8")

        details.add_child(guidance)
        return


    if message_service != null:
        var message := message_service.get_message(selected_id)

        if not message.is_empty():
            render_received_message(message)
            return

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

    var reward_satoshis: int = int(offer["reward"])

    var finance = get_tree().current_scene.get_node_or_null(
        "FinanceService"
    )

    var reward := make_label(
        Currency.format_btc(reward_satoshis), 24
    )

    reward.modulate = Color("#79d5a4")
    reward_layout.add_child(reward)

    var reward_estimate := MoneyLabel.new()

    reward_estimate.add_theme_font_size_override(
        "font_size", 14
    )

    reward_estimate.modulate = Color("#94a3b8")

    reward_layout.add_child(reward_estimate)

    reward_estimate.configure(
        finance,
        reward_satoshis,
        "",
        false,
        true
    )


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


func create_received_message_card(message: Dictionary) -> void:
    var id: String = str(message["id"])
    var unread: bool = not message["read"]

    var card := Button.new()

    card.text = (
        str(message["sender"])
        + "\n"
        + str(message["subject"])
        + "\n"
        + ("Nova mensagem" if unread else "Lida")
    )

    card.alignment = HORIZONTAL_ALIGNMENT_LEFT
    card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    card.custom_minimum_size.y = 88
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.toggle_mode = true
    card.button_group = message_buttons

    card.add_theme_font_size_override("font_size", 13)

    DesktopTheme.style_button(card)

    card.add_theme_stylebox_override(
        "normal",
        DesktopTheme.panel_style(Color("#192432"), 8)
    )

    var selected := DesktopTheme.panel_style(
        Color("#263b4d"), 8
    )

    selected.border_color = Color("#6288a8")

    card.add_theme_stylebox_override("pressed", selected)
    card.add_theme_stylebox_override("hover_pressed", selected)

    var color := Color("#8bbdf1") if unread else Color("#cbd5e1")

    card.add_theme_color_override("font_color", color)
    card.add_theme_color_override("font_pressed_color", color)

    card.button_pressed = id == selected_id
    card.pressed.connect(select_message.bind(id))

    message_list.add_child(card)

    if id == INVESTIGATION_MESSAGE_ID and unread:
        add_guidance_pulse(card)

    elif id.begins_with("security-incident:") and (
        unread or (
            authentication_guidance_active
            and id != selected_id
        )
    ):
        add_guidance_pulse(card)


func render_received_message(message: Dictionary) -> void:
    var category := make_label("MENSAGEM RECEBIDA", 12)
    category.modulate = Color("#8bbdf1")
    details.add_child(category)

    var title := make_label(str(message["subject"]), 23)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    details.add_child(title)

    var sender := make_label(
        "Remetente: " + str(message["sender"])
    )

    sender.modulate = Color("#8294a6")
    details.add_child(sender)

    details.add_child(HSeparator.new())

    var body := make_label(str(message["body"]), 14)
    body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.add_theme_constant_override("line_spacing", 5)

    details.add_child(body)

    var username: String = str(
        message.get("username", "")
    )

    if not username.is_empty():
        add_copyable_field("NOME DE USUÁRIO", username)

    var address: String = str(message.get("link", ""))

    if not address.is_empty():
        details.add_child(HSeparator.new())

        var heading := make_label("ENDEREÇO DO SERVIDOR", 12)
        heading.modulate = Color("#8294a6")
        details.add_child(heading)

        var link := make_button(
            address,
            request_virtual_link.bind(address)
        )

        link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        link.alignment = HORIZONTAL_ALIGNMENT_LEFT
        link.custom_minimum_size.y = 38
        link.tooltip_text = "Abrir no navegador"

        link.add_theme_color_override(
            "font_color", Color("#8bbdf1")
        )

        details.add_child(link)

        if str(message["id"]).begins_with("security-incident:"):
            add_guidance_pulse(link)


func request_virtual_link(address: String) -> void:
    virtual_link_requested.emit(address)


func add_guidance_pulse(target: Control) -> void:
    var highlight := Panel.new()

    target.add_child(highlight)

    highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE

    highlight.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    highlight.offset_left = 1
    highlight.offset_top = 1
    highlight.offset_right = -1
    highlight.offset_bottom = -1

    var style := StyleBoxFlat.new()

    style.bg_color = Color.TRANSPARENT
    style.border_color = Color("#7fffd0")

    style.set_border_width_all(2)
    style.set_corner_radius_all(8)

    highlight.add_theme_stylebox_override("panel", style)

    var tween := highlight.create_tween()

    tween.set_loops()
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)

    tween.tween_property(
        highlight,
        "modulate:a",
        0.25,
        0.8
    )

    tween.tween_property(
        highlight,
        "modulate:a",
        1.0,
        0.8
    )


func add_copyable_field(
    heading: String,
    value: String
) -> void:
    var label := make_label(heading, 12)
    label.modulate = Color("#8294a6")

    details.add_child(label)

    var container := PanelContainer.new()

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#101722")
    style.border_color = Color("#354453")

    style.set_border_width_all(1)
    style.set_corner_radius_all(6)

    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 4
    style.content_margin_bottom = 4

    container.add_theme_stylebox_override(
        "panel", style
    )

    details.add_child(container)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)

    container.add_child(row)

    var value_button := Button.new()

    value_button.text = value
    value_button.flat = true
    value_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    value_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    value_button.custom_minimum_size.y = 34
    value_button.mouse_default_cursor_shape = (
        Control.CURSOR_POINTING_HAND
    )

    value_button.tooltip_text = "Clique para copiar"

    value_button.add_theme_color_override(
        "font_color", Color("#7fffd0")
    )

    row.add_child(value_button)

    var copy_button := Button.new()

    copy_button.text = "Copiar"
    copy_button.custom_minimum_size = Vector2(90, 34)
    copy_button.mouse_default_cursor_shape = (
        Control.CURSOR_POINTING_HAND
    )

    row.add_child(copy_button)

    value_button.pressed.connect(
        copy_message_value.bind(value, copy_button)
    )

    copy_button.pressed.connect(
        copy_message_value.bind(value, copy_button)
    )


func copy_message_value(
    value: String,
    button: Button
) -> void:
    DisplayServer.clipboard_set(value)

    button.text = "Copiado!"

    button.add_theme_color_override(
        "font_color", Color("#79d5a4")
    )

    await get_tree().create_timer(1.5).timeout

    if is_instance_valid(button):
        button.text = "Copiar"
        button.remove_theme_color_override("font_color")


func configure_authentication_guidance() -> void:
    authentication_guidance_active = true
    refresh()


func has_unread_investigation_message() -> bool:
    if message_service == null:
        return false

    var message := message_service.get_message(
        INVESTIGATION_MESSAGE_ID
    )

    return (
        not message.is_empty()
        and not message.get("read", true)
    )
