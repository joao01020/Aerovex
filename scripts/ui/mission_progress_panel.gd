extends PanelContainer

const ACCENT := Color("#7fffd0")
const MUTED := Color("#94a3b8")
const WARNING := Color("#ffb347")

var title_label: Label
var percentage_label: Label
var progress_bar: ProgressBar
var objective_list: VBoxContainer

var last_signature: String = ""


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()

    style.bg_color = Color(0.025, 0.06, 0.09, 0.94)
    style.border_color = Color(0.25, 0.45, 0.40, 0.7)

    style.set_border_width_all(1)
    style.set_corner_radius_all(6)

    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 10
    style.content_margin_bottom = 10

    add_theme_stylebox_override("panel", style)

    var layout := VBoxContainer.new()

    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_theme_constant_override("separation", 7)

    add_child(layout)

    var header := HBoxContainer.new()

    header.mouse_filter = Control.MOUSE_FILTER_IGNORE

    layout.add_child(header)

    title_label = create_label("", 14, ACCENT)

    title_label.text_overrun_behavior = (
        TextServer.OVERRUN_TRIM_ELLIPSIS
    )

    title_label.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    header.add_child(title_label)

    percentage_label = create_label("0%", 14, ACCENT)

    header.add_child(percentage_label)

    progress_bar = ProgressBar.new()

    progress_bar.max_value = 100.0
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size.y = 5
    progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var background := StyleBoxFlat.new()
    background.bg_color = Color("#26383d")

    var fill := StyleBoxFlat.new()
    fill.bg_color = ACCENT

    progress_bar.add_theme_stylebox_override(
        "background", background
    )

    progress_bar.add_theme_stylebox_override(
        "fill", fill
    )

    layout.add_child(progress_bar)

    objective_list = VBoxContainer.new()

    objective_list.mouse_filter = Control.MOUSE_FILTER_IGNORE

    objective_list.add_theme_constant_override(
        "separation", 5
    )

    layout.add_child(objective_list)

    hide()


func create_label(
    message: String,
    font_size: int,
    color: Color
) -> Label:
    var label := Label.new()

    label.text = message
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    label.add_theme_color_override(
        "font_color", color
    )

    return label


func update_mission(
    mission,
    drone_mode: bool,
    preparation: bool = false
) -> void:
    if mission == null:
        last_signature = ""
        hide()
        return

    var signature := "%s:%s:%s:%s" % [
        mission.mission_id,
        mission.get_progress_ratio(),
        drone_mode,
        preparation
    ]

    show()

    if signature == last_signature:
        return

    last_signature = signature

    title_label.text = mission.title.to_upper()

    var percentage: int = roundi(
        mission.get_progress_ratio() * 100.0
    )

    percentage_label.text = "%d%%" % percentage
    progress_bar.value = percentage

    title_label.add_theme_font_size_override(
        "font_size", 13 if drone_mode else 14
    )

    for child in objective_list.get_children():
        objective_list.remove_child(child)
        child.queue_free()

    if preparation:
        var preparation_label := create_label(
            "Prepare o equipamento",
            13,
            WARNING
        )

        objective_list.add_child(preparation_label)

        objective_list.add_child(
            create_label(
                "Preparação da operação",
                11,
                MUTED
            )
        )

        return

    var total: int = mission.objectives.size()
    var completed_count: int = 0
    var current_title: String = ""

    for objective in mission.objectives.values():
        if objective.is_completed():
            completed_count += 1
        elif current_title.is_empty():
            current_title = objective.title

    if percentage == 100:
        var completed_label := create_label(
            "Envie o arquivo pelo computador.",
            13,
            ACCENT
        )

        completed_label.autowrap_mode = (
            TextServer.AUTOWRAP_WORD_SMART
        )

        objective_list.add_child(completed_label)

    elif not current_title.is_empty():
        var current_label := create_label(
            "●  " + current_title,
            13,
            WARNING
        )

        current_label.autowrap_mode = (
            TextServer.AUTOWRAP_WORD_SMART
        )

        objective_list.add_child(current_label)

    var stage_label := create_label(
        "Etapa %d de %d" % [
            mini(completed_count + 1, total),
            total
        ],
        11,
        MUTED
    )

    if percentage == 100:
        stage_label.text = "Objetivos concluídos"

    objective_list.add_child(stage_label)


func update_incident(
    stage: int,
    instruction: String,
    drone_mode: bool,
    total_stages: int = 5
) -> void:
    var signature := "incident:%d:%s:%s:%d" % [
        stage,
        instruction,
        drone_mode,
        total_stages
    ]

    show()

    if signature == last_signature:
        return

    last_signature = signature

    title_label.text = "APAGANDO RASTROS"

    title_label.add_theme_font_size_override(
        "font_size", 13 if drone_mode else 14
    )

    var progress := (
        float(stage) / float(maxi(total_stages, 1))
    ) * 100.0

    percentage_label.text = "%d%%" % roundi(progress)
    progress_bar.value = progress

    for child in objective_list.get_children():
        objective_list.remove_child(child)
        child.queue_free()

    var instruction_label := create_label(
        instruction,
        13,
        WARNING
    )

    instruction_label.autowrap_mode = (
        TextServer.AUTOWRAP_WORD_SMART
    )

    objective_list.add_child(instruction_label)

    objective_list.add_child(
        create_label(
            "Etapa %d de %d" % [mini(stage + 1, total_stages), total_stages],
            11,
            MUTED
        )
    )

    objective_list.add_child(
        create_label(
            "Acesso silencioso — Suspensa",
            11,
            MUTED
        )
    )
