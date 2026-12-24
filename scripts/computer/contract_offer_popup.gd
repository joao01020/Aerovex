extends PanelContainer

const MoneyLabel = preload(
    "res://scripts/finance/money_label.gd"
)


const Currency = preload(
    "res://scripts/finance/currency.gd"
)


signal offer_postponed

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const ContractInbox = preload(
    "res://scripts/missions/contract_inbox.gd"
)

var inbox: ContractInbox

var title_label: Label
var sender_label: Label
var message_label: Label
var reward_label: MoneyLabel
var status_label: Label
var accept_button: Button
var highlight_style: StyleBoxFlat
var original_accept_style: StyleBox
var highlight_tween: Tween

var selected_id: String = ""
var desktop_active: bool = false


func initialize(contract_inbox: ContractInbox) -> void:
    inbox = contract_inbox

    mouse_filter = Control.MOUSE_FILTER_STOP

    add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#202d3b"), 10
        )
    )

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)

    add_child(layout)

    var header := make_label("NOVA PROPOSTA", 13)
    header.modulate = Color("#8bbdf1")

    layout.add_child(header)

    title_label = make_label("", 21)
    layout.add_child(title_label)

    sender_label = make_label("", 13)
    sender_label.modulate = Color("#8294a6")

    layout.add_child(sender_label)

    layout.add_child(HSeparator.new())

    message_label = make_label("", 14)
    layout.add_child(message_label)

    reward_label = MoneyLabel.new()
    reward_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    reward_label.add_theme_font_size_override("font_size", 22)
    reward_label.modulate = Color("#79d5a4")

    layout.add_child(reward_label)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)

    layout.add_child(actions)

    var decline := Button.new()
    decline.text = "Recusar"

    DesktopTheme.style_button(decline)

    decline.add_theme_color_override(
        "font_color", Color("#f07878")
    )

    decline.pressed.connect(decline_offer)
    actions.add_child(decline)

    var accept := Button.new()
    accept.text = "Aceitar"

    DesktopTheme.style_button(accept)

    accept.add_theme_color_override(
        "font_color", Color("#79d5a4")
    )

    accept.pressed.connect(accept_offer)
    actions.add_child(accept)

    accept_button = accept

    original_accept_style = (
        accept_button.get_theme_stylebox("normal")
    )

    var later := Button.new()
    later.text = "Depois"

    DesktopTheme.style_button(later)

    later.pressed.connect(postpone_offer)
    actions.add_child(later)

    status_label = make_label("", 13)
    status_label.modulate = Color("#f07878")

    layout.add_child(status_label)

    inbox.changed.connect(refresh)

    hide()


func make_label(
    value: String,
    font_size: int
) -> Label:
    var label := Label.new()

    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func set_desktop_active(active: bool) -> void:
    desktop_active = active

    if active:
        refresh()
    else:
        hide()


func refresh() -> void:
    if not desktop_active:
        hide()
        return

    var offers := inbox.get_pending_offers()

    if offers.is_empty():
        selected_id = ""
        hide()
        return

    var offer: Dictionary = offers[0]

    selected_id = str(offer["id"])

    title_label.text = str(offer["title"])

    sender_label.text = (
        "Remetente: " + str(offer["contractor"])
    )

    message_label.text = str(
        offer.get("summary", offer["description"])
    )

    var finance = get_tree().current_scene.get_node_or_null(
        "FinanceService"
    )

    reward_label.configure(
        finance,
        int(offer["reward"]),
        "Recompensa: "
    )

    status_label.text = ""

    show()
    move_to_front()


func accept_offer() -> void:
    if not desktop_active or selected_id.is_empty():
        return

    if not inbox.accept_offer(selected_id):
        status_label.text = (
            "Não foi possível aceitar a proposta."
        )


func decline_offer() -> void:
    if not desktop_active or selected_id.is_empty():
        return

    if not inbox.decline_offer(selected_id):
        status_label.text = (
            "Não foi possível recusar a proposta."
        )



func set_tutorial_highlight(enabled: bool) -> void:
    if not is_instance_valid(accept_button):
        return

    if highlight_tween != null and highlight_tween.is_valid():
        highlight_tween.kill()

    highlight_tween = null

    if not enabled:
        accept_button.add_theme_stylebox_override(
            "normal", original_accept_style
        )
        return

    highlight_style = StyleBoxFlat.new()

    highlight_style.bg_color = Color("#19352d")
    highlight_style.border_color = Color("#7fffd0")

    highlight_style.set_border_width_all(2)
    highlight_style.set_corner_radius_all(6)

    highlight_style.content_margin_left = 10
    highlight_style.content_margin_right = 10
    highlight_style.content_margin_top = 8
    highlight_style.content_margin_bottom = 8

    accept_button.add_theme_stylebox_override(
        "normal", highlight_style
    )

    highlight_tween = create_tween()
    highlight_tween.set_loops()

    highlight_tween.tween_property(
        highlight_style,
        "border_color",
        Color("#355b4c"),
        0.8
    )

    highlight_tween.tween_property(
        highlight_style,
        "border_color",
        Color("#7fffd0"),
        0.8
    )


func postpone_offer() -> void:
    hide()
    offer_postponed.emit()
