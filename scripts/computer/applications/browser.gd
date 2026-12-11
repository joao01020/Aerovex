extends VBoxContainer

const Network = preload(
    "res://scripts/computer/core/virtual_network.gd"
)

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const LoginPage = preload(
    "res://scripts/computer/web/login_page.gd"
)

const CCTV_DASHBOARD = preload(
    "res://scripts/computer/web/cctv_dashboard.gd"
)

var web_runtime

var network = Network.new()
var filesystem

var tabs: Array[Dictionary] = []
var active_tab: int = 0

var tab_bar: HBoxContainer
var address_input: LineEdit
var page_content: VBoxContainer
var back_button: Button
var forward_button: Button
var status_label: Label


func initialize(fs, runtime = null) -> void:
    filesystem = fs
    web_runtime = runtime

    size_flags_vertical = Control.SIZE_EXPAND_FILL
    size_flags_horizontal = Control.SIZE_EXPAND_FILL

    tab_bar = HBoxContainer.new()
    add_child(tab_bar)

    var toolbar := HBoxContainer.new()
    add_child(toolbar)

    back_button = make_button("<", go_back)
    toolbar.add_child(back_button)

    forward_button = make_button(">", go_forward)
    toolbar.add_child(forward_button)

    toolbar.add_child(
        make_button("Atualizar", render_page)
    )

    toolbar.add_child(
        make_button("Inicio", navigate.bind(Network.HOME))
    )

    address_input = LineEdit.new()

    address_input.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    address_input.placeholder_text = "Digite um endereco"
    address_input.text_submitted.connect(navigate)

    toolbar.add_child(address_input)

    toolbar.add_child(
        make_button("Ir", submit_address)
    )

    add_child(HSeparator.new())

    var panel := PanelContainer.new()

    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#101722"), 6)
    )

    add_child(panel)

    var scroll := ScrollContainer.new()

    scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    panel.add_child(scroll)

    page_content = VBoxContainer.new()

    page_content.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    page_content.add_theme_constant_override(
        "separation", 12
    )

    scroll.add_child(page_content)

    status_label = Label.new()
    status_label.text = "Rede virtual conectada"

    status_label.modulate = Color("#8294a6")

    add_child(status_label)

    new_tab()


func make_button(
    text: String,
    action: Callable
) -> Button:
    var button := Button.new()

    button.text = text
    DesktopTheme.style_button(button)
    button.pressed.connect(action)

    return button


func make_label(
    text: String,
    font_size: int = 16
) -> Label:
    var label := Label.new()

    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    return label


func clear_children(node: Node) -> void:
    for child in node.get_children():
        node.remove_child(child)
        child.queue_free()


func new_tab() -> void:
    if tabs.size() >= 6:
        return

    tabs.append({
        "history": [Network.HOME],
        "index": 0
    })

    active_tab = tabs.size() - 1

    render_page()


func switch_tab(index: int) -> void:
    active_tab = index
    render_page()


func close_tab(index: int) -> void:
    if tabs.size() == 1:
        tabs[0] = {
            "history": [Network.HOME],
            "index": 0
        }

        active_tab = 0
    else:
        tabs.remove_at(index)

        if index < active_tab:
            active_tab -= 1

        active_tab = clampi(
            active_tab, 0, tabs.size() - 1
        )

    render_page()


func current_address() -> String:
    var tab: Dictionary = tabs[active_tab]

    return str(tab["history"][tab["index"]])


func navigate(address: String) -> void:
    if web_runtime != null and web_runtime.registry.has_server(address):
        address = "http://" + web_runtime.registry.normalize_address(address)
    else:
        address = network.normalize(address)

    var tab: Dictionary = tabs[active_tab]

    if address == current_address():
        render_page()
        return

    var history: Array = tab["history"]

    history.resize(int(tab["index"]) + 1)
    history.append(address)

    tab["index"] = history.size() - 1

    render_page()


func submit_address() -> void:
    navigate(address_input.text)


func go_back() -> void:
    var tab: Dictionary = tabs[active_tab]

    if tab["index"] > 0:
        tab["index"] -= 1

    render_page()


func go_forward() -> void:
    var tab: Dictionary = tabs[active_tab]

    if tab["index"] < tab["history"].size() - 1:
        tab["index"] += 1

    render_page()


func render_tabs() -> void:
    clear_children(tab_bar)

    for index in range(tabs.size()):
        var tab: Dictionary = tabs[index]

        var address: String = tab["history"][tab["index"]]

        var page: Dictionary = network.get_page(address)

        var title: String = page.get("title", "Pagina")

        if web_runtime != null:
            var server: Dictionary = web_runtime.registry.resolve(address)

            if not server.is_empty():
                title = str(server.get("title", "Pagina"))

        if index == active_tab:
            title = "[" + title + "]"

        var group := HBoxContainer.new()

        group.add_child(
            make_button(title, switch_tab.bind(index))
        )

        group.add_child(
            make_button("x", close_tab.bind(index))
        )

        tab_bar.add_child(group)

    var add_button := make_button("+", new_tab)

    add_button.disabled = tabs.size() >= 6

    tab_bar.add_child(add_button)


func render_page() -> void:
    clear_children(page_content)

    var address := current_address()

    address_input.text = address

    var tab: Dictionary = tabs[active_tab]

    back_button.disabled = tab["index"] == 0

    forward_button.disabled = (
        tab["index"] >= tab["history"].size() - 1
    )

    render_tabs()

    status_label.text = "Rede virtual conectada"

    if web_runtime != null:
        var server: Dictionary = web_runtime.registry.resolve(address)

        if not server.is_empty():
            render_virtual_server(server)
            return

    if address == Network.HOME:
        render_home()
        return

    var page: Dictionary = network.get_page(address)

    if page.is_empty():
        page_content.add_child(
            make_label("Pagina nao encontrada", 26)
        )

        page_content.add_child(
            make_label("Endereco indisponivel: " + address)
        )

        return

    page_content.add_child(
        make_label(page["title"], 28)
    )

    page_content.add_child(
        make_label(page["description"], 18)
    )

    page_content.add_child(HSeparator.new())

    page_content.add_child(
        make_label(page.get("content", ""))
    )

    if address == "aero://developer":
        page_content.add_child(
            make_button(
                "Baixar example.hurtip",
                download_file.bind("example.hurtip")
            )
        )

    if address == "aero://tech":
        page_content.add_child(
            make_button(
                "Baixar drone-guide.txt",
                download_file.bind("drone-guide.txt")
            )
        )


func render_home() -> void:
    var title := make_label("Network", 32)

    title.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    page_content.add_child(title)

    var subtitle := make_label("Explore a rede.")

    subtitle.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    page_content.add_child(subtitle)

    var search_input := LineEdit.new()

    search_input.placeholder_text = "Pesquisar na rede..."

    search_input.text_submitted.connect(render_search)

    page_content.add_child(search_input)

    var grid := GridContainer.new()

    grid.columns = 2

    grid.add_theme_constant_override(
        "h_separation", 10
    )

    grid.add_theme_constant_override(
        "v_separation", 10
    )

    page_content.add_child(grid)

    for address in Network.SITES:
        var site: Dictionary = Network.SITES[address]

        var button := make_button(
            site["title"],
            navigate.bind(address)
        )

        button.tooltip_text = site["description"]

        button.custom_minimum_size = Vector2(0, 60)

        button.size_flags_horizontal = (
            Control.SIZE_EXPAND_FILL
        )

        grid.add_child(button)


func render_search(query: String) -> void:
    clear_children(page_content)

    page_content.add_child(
        make_label("Resultados: " + query, 24)
    )

    var results: PackedStringArray = network.search(query)

    if results.is_empty():
        page_content.add_child(
            make_label("Nenhum resultado encontrado.")
        )

    for address in results:
        var site: Dictionary = network.get_page(address)

        page_content.add_child(
            make_button(
                site["title"],
                navigate.bind(address)
            )
        )

        page_content.add_child(
            make_label(site["description"])
        )

    page_content.add_child(
        make_button("Nova pesquisa", render_page)
    )


func download_file(filename: String) -> void:
    if network.download(filename, filesystem):
        status_label.text = (
            "Download concluido: " + filename
        )
    else:
        status_label.text = (
            "Download indisponivel ou arquivo existente."
        )


func render_virtual_server(information: Dictionary) -> void:
    var server_id := str(information["id"])

    if not web_runtime.authentication.is_authenticated(server_id):
        var login = LoginPage.new()

        page_content.add_child(login)

        login.initialize(
            web_runtime.authentication,
            information
        )

        var desktop = get_tree().get_first_node_in_group(
            "computer_desktop"
        )

        if is_instance_valid(desktop):
            if server_id == "cctv-server-001":
                if desktop.is_authentication_guidance_active():
                    login.configure_guidance()

                    login.login_succeeded.connect(
                        desktop.complete_authentication_guidance
                    )

        login.login_succeeded.connect(
            render_page,
            CONNECT_DEFERRED
        )
        return

    if str(information.get("type", "")) == "surveillance":
        var dashboard = CCTV_DASHBOARD.new()

        page_content.add_child(dashboard)

        dashboard.initialize(
            information,
            web_runtime.authentication.get_session_user(
                server_id
            ),
            web_runtime.recordings,
            filesystem
        )

        dashboard.logout_requested.connect(
            logout_server.bind(server_id),
            CONNECT_DEFERRED
        )

        return

    page_content.add_child(
        make_label(str(information["title"]), 28)
    )

    page_content.add_child(
        make_label("Sessão autenticada.", 18)
    )

    page_content.add_child(
        make_label(
            "Usuário: " +
            web_runtime.authentication.get_session_user(server_id)
        )
    )

    page_content.add_child(
        make_button("Sair", logout_server.bind(server_id))
    )


func logout_server(server_id: String) -> void:
    web_runtime.authentication.logout(server_id)
    render_page()
