extends VBoxContainer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

const SecurityService = preload(
    "res://scripts/computer/security/security_service.gd"
)

const Mission03 = preload(
    "res://scripts/missions/contracts/mission_03.gd"
)

const MissionManager = preload(
    "res://scripts/missions/mission_manager.gd"
)

const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var mission_manager: MissionManager
var investigation_event_id: String = ""
var filesystem
var quarantine_error: String = ""


var analysis_bars: Dictionary = {}

var security: SecurityService

var status_label: Label
var threat_list: VBoxContainer


func initialize(
    service: SecurityService,
    missions: MissionManager,
    event_id: String,
    virtual_filesystem
) -> void:
    filesystem = virtual_filesystem
    security = service
    mission_manager = missions
    investigation_event_id = event_id

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 16)

    add_child(make_label("Segurança do sistema", 22))

    var protection_panel := PanelContainer.new()

    protection_panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#192432"), 8)
    )

    add_child(protection_panel)

    var protection_layout := VBoxContainer.new()
    protection_layout.add_theme_constant_override(
        "separation", 8
    )

    protection_panel.add_child(protection_layout)

    var protection_title := make_label(
        "Proteção ativa", 20
    )

    protection_title.modulate = Color("#73dba9")
    protection_layout.add_child(protection_title)

    status_label = make_label("", 14)
    protection_layout.add_child(status_label)

    add_child(HSeparator.new())
    add_child(make_label("Ameaças detectadas", 18))

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

    scroll.horizontal_scroll_mode = (
        ScrollContainer.SCROLL_MODE_DISABLED
    )

    add_child(scroll)

    threat_list = VBoxContainer.new()
    threat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    threat_list.add_theme_constant_override(
        "separation", 10
    )

    scroll.add_child(threat_list)

    security.changed.connect(
        refresh, CONNECT_DEFERRED
    )

    mission_manager.changed.connect(
        refresh, CONNECT_DEFERRED
    )

    refresh()


func make_label(
    value: String,
    font_size: int = 14
) -> Label:
    var label := Label.new()

    label.text = value
    label.add_theme_font_size_override(
        "font_size", font_size
    )

    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    return label


func refresh() -> void:
    analysis_bars.clear()

    for child in threat_list.get_children():
        threat_list.remove_child(child)
        child.queue_free()

    var count: int = 0

    for event in security.get_history():
        if event["status"] == "pending":
            continue

        create_threat_panel(event)
        count += 1

    if count == 0:
        status_label.text = "Nenhuma ameaça detectada."

        threat_list.add_child(
            make_label("Não há incidentes registrados.")
        )

    elif count == 1:
        status_label.text = "Uma ameaça foi bloqueada."

    else:
        status_label.text = (
            "%d ameaças foram bloqueadas." % count
        )


func create_threat_panel(event: Dictionary) -> void:
    var panel := PanelContainer.new()

    panel.add_theme_stylebox_override(
        "panel",
        DesktopTheme.panel_style(Color("#192432"), 8)
    )

    threat_list.add_child(panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)

    panel.add_child(layout)

    var heading := make_label(
        "Atividade maliciosa desconhecida", 17
    )

    heading.modulate = Color("#f07878")

    layout.add_child(heading)
    layout.add_child(HSeparator.new())

    var identified: bool = (
        event.get("origin", "unknown") == "usb"
    )

    var origin: String = (
        "Dispositivo USB" if identified else "Desconhecida"
    )

    var filename: String = (
        str(event["file"]) if identified else "Não identificado"
    )

    layout.add_child(make_label("Origem: " + origin))
    layout.add_child(make_label("Arquivo: " + filename))
    layout.add_child(make_label("Risco: Alto"))

    var status := make_label(
        "Status: Em quarentena"
        if event["quarantined"]
        else "Status: Ameaça bloqueada"
    )
    status.modulate = Color("#73dba9")

    layout.add_child(status)

    var description := make_label(
        "Uma investigação é necessária para identificar "
        + "a origem da ameaça.",
        13
    )

    description.modulate = Color("#8294a6")

    layout.add_child(description)

    create_analysis_interface(layout, event)


func can_investigate(event_id: String) -> bool:
    if event_id != investigation_event_id:
        return false

    var mission = mission_manager.get_active_mission()

    return (
        mission != null
        and mission == mission_manager.get_mission(
            Mission03.MISSION_ID
        )
    )


func create_guided_button(
    layout: VBoxContainer,
    title: String,
    callback: Callable
) -> void:
    var button := Button.new()

    button.text = title
    button.custom_minimum_size.y = 42

    button.pressed.connect(callback)

    layout.add_child(button)

    var highlight = TutorialHighlight.new()

    highlight.attach_to(button)
    highlight.set_active(true)


func create_analysis_interface(
    layout: VBoxContainer,
    event: Dictionary
) -> void:
    var event_id := str(event["id"])
    var analysis := str(
        event.get("analysis", "not_started")
    )

    if analysis == "not_started":
        if can_investigate(event_id):
            create_guided_button(
                layout,
                "Iniciar análise profunda",
                start_analysis.bind(event_id)
            )

        return

    layout.add_child(HSeparator.new())

    if analysis == "running":
        layout.add_child(
            make_label("Analisando atividades suspeitas...")
        )

        var progress := ProgressBar.new()

        progress.min_value = 0.0
        progress.max_value = 1.0
        progress.step = 0.0
        progress.custom_minimum_size.y = 22

        progress.value = security.get_analysis_progress(
            event_id
        )

        layout.add_child(progress)

        analysis_bars[event_id] = progress

        return

    if analysis == "completed":
        var completed := make_label(
            "Análise concluída", 17
        )

        completed.modulate = Color("#73dba9")

        layout.add_child(completed)

        if event.get("report_reviewed", false):
            create_security_report(layout, event)
            create_trace_interface(layout, event)

        elif can_investigate(event_id):
            create_guided_button(
                layout,
                "Consultar relatório de segurança",
                open_report.bind(event_id)
            )


func start_analysis(event_id: String) -> void:
    if not can_investigate(event_id):
        return

    if security.begin_deep_scan(event_id):
        print("[Security] Deep scan started.")


func open_report(event_id: String) -> void:
    if not can_investigate(event_id):
        return

    if security.review_report(event_id):
        print("[Security] Security report reviewed.")


func create_security_report(
    layout: VBoxContainer,
    event: Dictionary
) -> void:
    layout.add_child(HSeparator.new())

    layout.add_child(
        make_label("Relatório de segurança", 19)
    )

    layout.add_child(
        make_label("Tipo provável: Spyware")
    )

    var risk := make_label("Nível de risco: Crítico")
    risk.modulate = Color("#f07878")
    layout.add_child(risk)

    layout.add_child(
        make_label("Tentativas de acesso identificadas:", 16)
    )

    for information in [
        "Endereço IP",
        "Identificação do computador",
        "Arquivos pessoais",
        "Carteira digital"
    ]:
        layout.add_child(
            make_label("• " + information)
        )

    var connection := make_label(
        "Comunicação externa: Bloqueada"
    )

    connection.modulate = Color("#73dba9")

    layout.add_child(connection)

    layout.add_child(
        make_label("Vazamento de dados: Não confirmado")
    )




func _process(_delta: float) -> void:
    if security == null:
        return

    for event_id in analysis_bars:
        var progress: ProgressBar = analysis_bars[event_id]

        if is_instance_valid(progress):
            progress.value = security.get_analysis_progress(
                event_id
            )


func create_trace_interface(
    layout: VBoxContainer,
    event: Dictionary
) -> void:
    var event_id := str(event["id"])

    if event["origin"] == "unknown":
        if can_investigate(event_id):
            create_guided_button(
                layout,
                "Rastrear arquivo de origem",
                trace_threat_origin.bind(event_id)
            )

        return

    layout.add_child(HSeparator.new())

    var heading := make_label(
        "Origem da ameaça identificada", 18
    )

    heading.modulate = Color("#f07878")

    layout.add_child(heading)

    layout.add_child(
        make_label("Arquivo: " + str(event["file"]))
    )

    layout.add_child(
        make_label(
            "Localização: " + str(event["file_path"])
        )
    )

    layout.add_child(
        make_label(
            "O arquivo infectado corresponde ao arquivo "
            + "recuperado do pendrive durante o último contrato."
        )
    )

    if event["quarantined"]:
        var success := make_label(
            "Arquivo isolado com sucesso.", 17
        )

        success.modulate = Color("#73dba9")

        layout.add_child(success)

        layout.add_child(
            make_label(
                "Nunca conecte dispositivos USB de origem "
                + "desconhecida ao seu computador confiável."
            )
        )

        return

    if not quarantine_error.is_empty():
        var error := make_label(quarantine_error)
        error.modulate = Color("#f07878")
        layout.add_child(error)

    if can_investigate(event_id):
        create_guided_button(
            layout,
            "Colocar em quarentena",
            quarantine_selected_file.bind(event_id)
        )


func trace_threat_origin(event_id: String) -> void:
    if not can_investigate(event_id):
        return

    if security.trace_origin(event_id):
        print("[Security] Malicious file identified.")


func quarantine_selected_file(event_id: String) -> void:
    if not can_investigate(event_id):
        return

    if security.quarantine_threat(event_id, filesystem):
        quarantine_error = ""
        print("[Security] Malicious file quarantined.")
    else:
        quarantine_error = (
            "Não foi possível isolar o arquivo. "
            + "Verifique se ele ainda está disponível."
        )

        call_deferred("refresh")
