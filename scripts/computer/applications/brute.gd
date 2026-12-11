extends VBoxContainer

signal guidance_completed

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var guidance_enabled: bool = false
var guidance_label: Label
var username_highlight: Panel
var start_highlight: Panel

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const BruteForceService = preload(
    "res://scripts/network/web/brute_force_service.gd"
)

const CredentialDictionary = preload(
    "res://scripts/network/web/credential_dictionary.gd"
)

var runtime
var service := BruteForceService.new()

var address_input: LineEdit
var username_input: LineEdit
var dictionary_input: OptionButton

var start_button: Button
var cancel_button: Button
var copy_button: Button
var copy_highlight: Panel

var progress_bar: ProgressBar
var progress_label: Label
var status_label: Label
var result_label: Label


func initialize(web_runtime) -> void:
    runtime = web_runtime

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    var scroll := ScrollContainer.new()

    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    add_child(scroll)

    var layout := VBoxContainer.new()
    layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    layout.add_theme_constant_override("separation", 10)

    scroll.add_child(layout)

    var heading := make_label(
        "Recuperação de credenciais", 22
    )

    layout.add_child(heading)

    var description := make_label(
        "Configure os parâmetros da operação.", 13
    )

    description.modulate = Color("#8294a6")
    layout.add_child(description)

    guidance_label = make_label("", 14)
    guidance_label.modulate = Color("#7fffd0")
    guidance_label.hide()

    layout.add_child(guidance_label)

    layout.add_child(HSeparator.new())

    layout.add_child(make_label("Endereço do servidor"))

    address_input = LineEdit.new()
    address_input.placeholder_text = "Endereço IP"
    address_input.custom_minimum_size.y = 34
    layout.add_child(address_input)

    layout.add_child(make_label("Nome de usuário"))

    username_input = LineEdit.new()
    username_input.placeholder_text = "Usuário"
    username_input.custom_minimum_size.y = 34
    layout.add_child(username_input)

    username_highlight = TutorialHighlight.new()
    username_highlight.attach_to(username_input)

    username_input.text_changed.connect(
        on_guidance_input_changed
    )

    address_input.text_changed.connect(
        on_guidance_input_changed
    )

    layout.add_child(make_label("Lista de senhas"))

    dictionary_input = OptionButton.new()
    dictionary_input.custom_minimum_size.y = 34

    for id in CredentialDictionary.get_ids():
        dictionary_input.add_item(id)

    layout.add_child(dictionary_input)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)

    layout.add_child(actions)

    start_button = make_button(
        "Iniciar operação",
        start_operation
    )

    start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    actions.add_child(start_button)

    start_highlight = TutorialHighlight.new()
    start_highlight.attach_to(start_button)

    cancel_button = make_button(
        "Cancelar",
        cancel_operation
    )

    cancel_button.disabled = true
    actions.add_child(cancel_button)

    var output_panel := PanelContainer.new()

    output_panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#0b1119"), 8)
    )

    layout.add_child(output_panel)

    var output := VBoxContainer.new()
    output.add_theme_constant_override("separation", 8)
    output_panel.add_child(output)

    var output_heading := make_label(
        "REGISTRO DA OPERAÇÃO", 12
    )

    output_heading.modulate = Color("#8294a6")
    output.add_child(output_heading)

    status_label = make_label(
        "Aguardando início da operação...", 13
    )

    output.add_child(status_label)

    progress_bar = ProgressBar.new()
    progress_bar.max_value = 100
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size.y = 8

    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("#79d5a4")
    fill.set_corner_radius_all(4)

    progress_bar.add_theme_stylebox_override(
        "fill", fill
    )

    output.add_child(progress_bar)

    progress_label = make_label("0%", 12)
    output.add_child(progress_label)

    result_label = make_label("", 18)
    result_label.modulate = Color("#79d5a4")
    result_label.hide()

    output.add_child(result_label)

    copy_button = make_button(
        "Copiar senha",
        copy_result
    )

    copy_button.hide()
    output.add_child(copy_button)

    copy_highlight = TutorialHighlight.new()
    copy_highlight.attach_to(copy_button)

    service.state_changed.connect(on_state_changed)
    service.progress_changed.connect(on_progress_changed)


func _process(delta: float) -> void:
    service.update(delta)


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


func make_button(
    value: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = value
    button.custom_minimum_size.y = 36

    DesktopTheme.style_button(button)

    button.pressed.connect(action)

    return button


func start_operation() -> void:
    result_label.hide()
    copy_button.hide()

    if dictionary_input.selected < 0:
        return

    var dictionary_id := dictionary_input.get_item_text(
        dictionary_input.selected
    )

    if not service.start(
        runtime,
        address_input.text,
        username_input.text,
        dictionary_id
    ):
        status_label.text = (
            "Não foi possível iniciar. "
            + "Verifique os parâmetros informados."
        )

        status_label.modulate = Color("#f07878")
        progress_bar.value = 0
        progress_label.text = "0%"

        return

    print("[Brute] Simulation started.")


func cancel_operation() -> void:
    service.cancel()


func on_progress_changed(ratio: float) -> void:
    progress_bar.value = ratio * 100.0

    progress_label.text = "%d / %d entradas | %d%%" % [
        service.get_processed_entries(),
        service.get_total_entries(),
        int(ratio * 100.0)
    ]


func on_state_changed(state: int) -> void:
    var running := state == BruteForceService.State.RUNNING

    start_button.disabled = running
    cancel_button.disabled = not running

    address_input.editable = not running
    username_input.editable = not running
    dictionary_input.disabled = running

    update_guidance()

    match state:
        BruteForceService.State.RUNNING:
            status_label.text = "Processando lista..."
            status_label.modulate = Color("#8bbdf1")

        BruteForceService.State.COMPLETED:
            status_label.text = "Credencial encontrada."
            status_label.modulate = Color("#79d5a4")

            result_label.text = (
                "Senha: " + service.get_result()
            )

            result_label.show()
            copy_button.show()

            if guidance_enabled:
                update_guidance()

            print("[Brute] Simulation completed.")

        BruteForceService.State.FAILED:
            status_label.text = (
                "Nenhuma credencial encontrada."
            )

            status_label.modulate = Color("#f07878")

            print("[Brute] Simulation failed.")

        BruteForceService.State.CANCELLED:
            status_label.text = "Operação cancelada."
            status_label.modulate = Color("#8294a6")


func copy_result() -> void:
    var password := service.get_result()

    if password.is_empty():
        return

    DisplayServer.clipboard_set(password)

    if guidance_enabled:
        guidance_enabled = false
        update_guidance()
        guidance_completed.emit()

    status_label.text = "Senha copiada."


func configure_guidance(address: String) -> void:
    guidance_enabled = true

    address_input.text = address

    username_input.placeholder_text = (
        "Cole o usuário recebido na mensagem"
    )

    for index in range(dictionary_input.item_count):
        if dictionary_input.get_item_text(index) == "basic.list":
            dictionary_input.select(index)
            break

    update_guidance()

    print("[Tutorial] Brute target configured: ", address)


func on_guidance_input_changed(_value: String) -> void:
    update_guidance()


func update_guidance() -> void:
    if not is_instance_valid(guidance_label):
        return

    copy_highlight.set_active(false)

    if not guidance_enabled:
        guidance_label.hide()
        username_highlight.set_active(false)
        start_highlight.set_active(false)
        return

    if copy_button.visible and not service.is_running():
        username_highlight.set_active(false)
        start_highlight.set_active(false)
        copy_highlight.set_active(true)

        guidance_label.show()
        guidance_label.text = (
            "Copie a senha encontrada e retorne às mensagens."
        )
        return

    if service.is_running():
        guidance_label.hide()
        username_highlight.set_active(false)
        start_highlight.set_active(false)
        return

    var has_username: bool = (
        not username_input.text.strip_edges().is_empty()
    )

    var valid_address: bool = (
        runtime.registry.has_server(address_input.text)
    )

    guidance_label.show()

    username_highlight.set_active(
        valid_address and not has_username
    )

    start_highlight.set_active(
        valid_address and has_username
    )

    start_button.disabled = (
        not valid_address or not has_username
    )

    if not valid_address:
        guidance_label.text = (
            "Informe o endereço recebido na mensagem."
        )

    elif not has_username:
        guidance_label.text = (
            "Cole o nome de usuário informado pelo contratante."
        )

    else:
        guidance_label.text = (
            "Clique em Iniciar operação para continuar."
        )


func is_waiting_for_password_copy() -> bool:
    return (
        guidance_enabled
        and is_instance_valid(copy_button)
        and copy_button.visible
        and not service.is_running()
        and not service.get_result().is_empty()
    )
