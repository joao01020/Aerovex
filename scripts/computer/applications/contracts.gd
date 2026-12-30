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

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

var manager: MissionManager

var contract_list: ItemList
var details: VBoxContainer
var status_label: Label
var filter: OptionButton

var selected_id: String = ""

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

var contract_highlight: Panel
var submit_highlight: Panel
var submit_button: Button
var details_scroll: ScrollContainer


func initialize(
    mission_manager: MissionManager
) -> void:
    manager = mission_manager

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 8)

    var header := HBoxContainer.new()
    add_child(header)

    var heading := Label.new()
    heading.text = "Central de contratos"
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    heading.add_theme_font_size_override("font_size", 20)

    header.add_child(heading)

    header.add_child(
        make_button("Atualizar", refresh)
    )

    add_child(HSeparator.new())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 12)

    add_child(body)

    var sidebar := VBoxContainer.new()
    sidebar.custom_minimum_size.x = 200

    body.add_child(sidebar)

    filter = OptionButton.new()

    filter.add_item("Todos")
    filter.add_item("Em andamento")
    filter.add_item("Concluídos")
    filter.add_item("Abandonados")

    filter.item_selected.connect(on_filter_changed)

    sidebar.add_child(filter)

    contract_list = ItemList.new()
    contract_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    contract_list.item_selected.connect(select_contract)

    sidebar.add_child(contract_list)

    body.add_child(VSeparator.new())

    var scroll := ScrollContainer.new()
    details_scroll = scroll
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    body.add_child(scroll)

    details = VBoxContainer.new()
    details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_theme_constant_override("separation", 8)

    scroll.add_child(details)

    add_child(HSeparator.new())

    status_label = Label.new()
    status_label.modulate = Color("#8294a6")

    add_child(status_label)

    contract_highlight = TutorialHighlight.new()
    contract_list.add_child(contract_highlight)

    manager.changed.connect(refresh)

    refresh()


func make_button(
    label: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = label

    DesktopTheme.style_button(button)

    button.pressed.connect(action)

    return button


func make_label(
    value: String,
    font_size: int = 14
) -> Label:
    var label := Label.new()

    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func on_filter_changed(_index: int) -> void:
    selected_id = ""
    refresh()


func matches_filter(state: int) -> bool:
    if state == Mission.State.DECLINED:
        return false

    match filter.selected:
        1:
            return state in [
                Mission.State.ACCEPTED,
                Mission.State.IN_PROGRESS,
                Mission.State.READY_TO_SUBMIT,
                Mission.State.SUSPENDED
            ]

        2:
            return state == Mission.State.COMPLETED

        3:
            return state == Mission.State.ABANDONED

        _:
            return true


func refresh() -> void:
    contract_list.clear()

    var missions := manager.get_all_missions()
    var selected_index: int = -1

    for mission in missions:
        if not matches_filter(mission["state"]):
            continue

        var index := contract_list.add_item(
            str(mission["title"])
        )

        contract_list.set_item_metadata(
            index, mission["id"]
        )

        contract_list.set_item_tooltip(
            index,
            get_state_label(mission["state"])
        )

        if mission["id"] == selected_id:
            selected_index = index

    if selected_index == -1:
        if contract_list.item_count > 0 and not is_delivery_guided():
            selected_index = 0
        else:
            selected_id = ""

    if selected_index >= 0:
        contract_list.select(selected_index)

        selected_id = str(
            contract_list.get_item_metadata(
                selected_index
            )
        )

    status_label.text = (
        str(manager.get_available_missions().size())
        + " disponível(is) | "
        + str(manager.get_completed_missions().size())
        + " concluído(s)"
    )

    render_details()


func select_contract(index: int) -> void:
    selected_id = str(
        contract_list.get_item_metadata(index)
    )

    render_details()


func get_state_label(state: int) -> String:
    match state:
        Mission.State.AVAILABLE:
            return "Disponível"

        Mission.State.ACCEPTED:
            return "Aceito"

        Mission.State.IN_PROGRESS:
            return "Em andamento"

        Mission.State.READY_TO_SUBMIT:
            return "Aguardando envio"

        Mission.State.COMPLETED:
            return "Concluído"

        Mission.State.DECLINED:
            return "Recusado"

        Mission.State.ABANDONED:
            return "Abandonado"

        Mission.State.SUSPENDED:
            return "Suspenso"

        _:
            return "Desconhecido"


func render_details() -> void:
    submit_button = null
    submit_highlight = null

    for child in details.get_children():
        details.remove_child(child)
        child.queue_free()

    var mission := manager.get_mission(selected_id)

    if mission == null:
        details.add_child(
            make_label("Nenhum contrato nesta categoria.")
        )

        return

    var state_label := make_label(
        get_state_label(mission.state)
    )

    state_label.modulate = Color("#8bbdf1")

    details.add_child(state_label)

    details.add_child(
        make_label(mission.title, 23)
    )

    var contractor := make_label(
        "Contratante: " + mission.contractor
    )

    contractor.modulate = Color("#8294a6")

    details.add_child(contractor)

    details.add_child(
        make_label(mission.description)
    )

    var reward := MoneyLabel.new()

    reward.add_theme_font_size_override("font_size", 20)
    reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    reward.configure(
        get_tree().current_scene.get_node_or_null("FinanceService"),
        mission.reward,
        "Recompensa: "
    )

    reward.modulate = Color("#79d5a4")

    details.add_child(reward)

    details.add_child(HSeparator.new())

    details.add_child(
        make_label(
            "Objetivos: %d/%d" % [
                mission.get_completed_count(),
                mission.get_objective_count()
            ],
            17
        )
    )

    var progress := ProgressBar.new()

    progress.max_value = 100.0
    progress.value = mission.get_progress_ratio() * 100.0

    details.add_child(progress)

    var information := mission.get_information()

    for objective in information["objectives"]:
        render_objective(objective, mission)

    details.add_child(HSeparator.new())

    render_actions(mission)


func render_objective(
    objective: Dictionary,
    mission: Mission
) -> void:
    var panel := PanelContainer.new()

    panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(
            Color("#1b2836"), 6
        )
    )

    details.add_child(panel)

    var layout := VBoxContainer.new()
    panel.add_child(layout)

    var locked: bool = false

    for dependency in objective["dependencies"]:
        var required := mission.get_objective(dependency)

        if required == null or not required.is_completed():
            locked = true
            break

    var prefix: String = "[ ] "

    if objective["completed"]:
        prefix = "[OK] "
    elif locked:
        prefix = "[Bloqueado] "

    var title_label := make_label(
        prefix + str(objective["title"]),
        15
    )

    if objective["completed"]:
        title_label.modulate = Color("#79d5a4")
    elif locked:
        title_label.modulate = Color("#8294a6")

    layout.add_child(title_label)

    var description := make_label(
        str(objective["description"]), 13
    )

    description.modulate = Color("#8294a6")

    layout.add_child(description)

    if not objective["completed"] and not locked:
        var progress := ProgressBar.new()

        progress.max_value = 100.0
        progress.value = float(objective["percentage"])

        layout.add_child(progress)


func render_actions(mission: Mission) -> void:
    var actions := HBoxContainer.new()
    details.add_child(actions)

    var id := mission.mission_id

    match mission.state:
        Mission.State.AVAILABLE:
            var accept := make_button(
                "Aceitar contrato",
                accept_contract.bind(id)
            )

            accept.disabled = (
                manager.has_active_mission()
                or manager.has_suspended_mission()
            )

            actions.add_child(accept)

            actions.add_child(
                make_button(
                    "Recusar",
                    decline_contract.bind(id)
                )
            )

        Mission.State.ACCEPTED, Mission.State.IN_PROGRESS:
            var submit := make_button(
                "Enviar registros",
                submit_contract.bind(id)
            )

            submit.disabled = true

            actions.add_child(submit)

            actions.add_child(
                make_button(
                    "Abandonar",
                    abandon_contract.bind(id)
                )
            )

        Mission.State.READY_TO_SUBMIT:
            submit_button = make_button(
                "Enviar registros",
                submit_contract.bind(id)
            )

            actions.add_child(submit_button)

            submit_highlight = TutorialHighlight.new()
            submit_highlight.attach_to(submit_button)

            actions.add_child(
                make_button(
                    "Abandonar",
                    abandon_contract.bind(id)
                )
            )

        Mission.State.DECLINED:
            actions.add_child(
                make_button(
                    "Reconsiderar",
                    reconsider_contract.bind(id)
                )
            )

        Mission.State.ABANDONED:
            actions.add_child(
                make_button(
                    "Reiniciar contrato",
                    retry_contract.bind(id)
                )
            )

        Mission.State.SUSPENDED:
            var warning := make_label(
                "Operação comprometida. Conclua Apagando rastros para continuar."
            )

            warning.modulate = Color("#fbbf24")
            warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL

            actions.add_child(warning)

        Mission.State.COMPLETED:
            var completed := MoneyLabel.new()

            completed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

            completed.configure(
                get_tree().current_scene.get_node_or_null("FinanceService"),
                mission.reward,
                "Contrato concluído. Recompensa: "
            )

            completed.modulate = Color("#79d5a4")

            completed.size_flags_horizontal = (
                Control.SIZE_EXPAND_FILL
            )

            actions.add_child(completed)


func accept_contract(id: String) -> void:
    if manager.accept_mission(id):
        status_label.text = "Contrato aceito."
    else:
        status_label.text = "Não foi possível aceitar o contrato."


func decline_contract(id: String) -> void:
    if manager.decline_mission(id):
        status_label.text = "Contrato recusado."


func reconsider_contract(id: String) -> void:
    if manager.reconsider_mission(id):
        status_label.text = "Contrato disponível novamente."


func abandon_contract(id: String) -> void:
    if manager.abandon_mission(id):
        status_label.text = "Contrato abandonado."


func retry_contract(id: String) -> void:
    if manager.retry_mission(id):
        status_label.text = "Contrato reiniciado."


func submit_contract(id: String) -> void:
    var mission := manager.get_mission(id)

    if mission == null:
        return

    if manager.submit_mission(id):
        status_label.text = (
            "Contrato concluído. Você recebeu "
            + Currency.format_btc(mission.reward)
            + "."
        )

        status_label.modulate = Color("#79d5a4")
    else:
        status_label.text = "Existem objetivos pendentes."
        status_label.modulate = Color("#ffb347")


func get_guided_mission_id() -> String:
    var tutorial = get_tree().get_first_node_in_group(
        "tutorial_service"
    )

    if tutorial == null:
        return ""

    if tutorial.get_guidance_step() in [
        tutorial.Step.OPEN_CONTRACTS,
        tutorial.Step.SUBMIT_CONTRACT
    ]:
        return NightReconnaissance.MISSION_ID

    var second_step: int = tutorial.get_mission_02_step()
    var steps = tutorial.Mission02Tutorial.Step

    if second_step in [
        steps.SELECT_CONTRACT,
        steps.SUBMIT_CONTRACT
    ]:
        return "mission_02"

    return ""


func is_delivery_guided() -> bool:
    return not get_guided_mission_id().is_empty()

func _process(_delta: float) -> void:
    if not is_instance_valid(contract_highlight):
        return

    var highlight_contract := false
    var highlight_submit := false

    var guided_id := get_guided_mission_id()

    if is_visible_in_tree() and not guided_id.is_empty():
        if selected_id != guided_id:
            for index in range(contract_list.item_count):
                if contract_list.get_item_metadata(index) == guided_id:
                    var rect := contract_list.get_item_rect(index)

                    contract_highlight.position = rect.position
                    contract_highlight.size = rect.size

                    highlight_contract = true
                    break

        elif is_instance_valid(submit_button):
            highlight_submit = not submit_button.disabled

    contract_highlight.set_active(highlight_contract)

    if is_instance_valid(submit_highlight):
        if highlight_submit and not submit_highlight.visible:
            details_scroll.ensure_control_visible.call_deferred(
                submit_button
            )

        submit_highlight.set_active(highlight_submit)
