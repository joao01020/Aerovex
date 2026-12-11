extends VBoxContainer

signal login_succeeded

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

var authentication
var server_id: String

var username_input: LineEdit
var password_input: LineEdit
var status_label: Label

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var guidance_enabled: bool = false
var guidance_label: Label

var username_highlight: Panel
var password_highlight: Panel
var login_highlight: Panel


func initialize(
    service,
    information: Dictionary
) -> void:
    authentication = service
    server_id = str(information["id"])

    size_flags_horizontal = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 16)

    var heading := Label.new()
    heading.text = str(information["title"])
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 28)

    add_child(heading)

    var subtitle := Label.new()
    subtitle.text = str(information["name"])
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.modulate = Color("#8294a6")

    add_child(subtitle)

    var center := CenterContainer.new()
    add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size.x = 300

    panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#192432"), 8)
    )

    center.add_child(panel)

    var form := VBoxContainer.new()
    form.add_theme_constant_override("separation", 10)
    panel.add_child(form)

    var username_label := Label.new()
    username_label.text = "Usuário"
    form.add_child(username_label)

    username_input = LineEdit.new()
    username_input.placeholder_text = "Digite seu usuário"
    guidance_label = Label.new()
    guidance_label.modulate = Color("#7fffd0")
    guidance_label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    guidance_label.hide()
    form.add_child(guidance_label)

    form.add_child(username_input)

    username_highlight = TutorialHighlight.new()
    username_highlight.attach_to(username_input)

    username_input.text_changed.connect(
        on_guidance_input_changed
    )

    var password_label := Label.new()
    password_label.text = "Senha"
    form.add_child(password_label)

    password_input = LineEdit.new()
    password_input.placeholder_text = "Digite sua senha"
    password_input.secret = true

    password_input.text_submitted.connect(
        func(_value: String): submit_login()
    )

    form.add_child(password_input)

    password_highlight = TutorialHighlight.new()
    password_highlight.attach_to(password_input)

    password_input.text_changed.connect(
        on_guidance_input_changed
    )

    var login_button := Button.new()
    login_button.text = "Entrar"

    DesktopTheme.style_button(login_button)

    login_button.pressed.connect(submit_login)
    form.add_child(login_button)

    login_highlight = TutorialHighlight.new()
    login_highlight.attach_to(login_button)

    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    form.add_child(status_label)

    var footer := Label.new()
    footer.text = "Acesso restrito a usuários autorizados."
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.modulate = Color("#8294a6")
    footer.add_theme_font_size_override("font_size", 12)

    add_child(footer)


func submit_login() -> void:
    if authentication.authenticate(
        server_id,
        username_input.text,
        password_input.text
    ):
        guidance_enabled = false
        update_login_guidance()

        login_succeeded.emit()
        return

    status_label.text = "Usuário ou senha incorretos."
    status_label.modulate = Color("#ef4444")

    password_input.clear()
    update_login_guidance()


func configure_guidance() -> void:
    guidance_enabled = true
    update_login_guidance()


func on_guidance_input_changed(_value: String) -> void:
    update_login_guidance()


func update_login_guidance() -> void:
    if not guidance_enabled:
        guidance_label.hide()
        username_highlight.set_active(false)
        password_highlight.set_active(false)
        login_highlight.set_active(false)
        return

    var has_username := (
        not username_input.text.strip_edges().is_empty()
    )

    var has_password := (
        not password_input.text.is_empty()
    )

    guidance_label.show()

    username_highlight.set_active(
        not has_username
    )

    password_highlight.set_active(
        has_username and not has_password
    )

    login_highlight.set_active(
        has_username and has_password
    )

    if not has_username:
        guidance_label.text = (
            "Informe o usuário recebido na mensagem."
        )

    elif not has_password:
        guidance_label.text = (
            "Cole a senha encontrada pelo Brute."
        )

    else:
        guidance_label.text = (
            "Clique em Entrar para continuar."
        )
