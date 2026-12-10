extends VBoxContainer

const Interpreter = preload(
    "res://scripts/computer/core/command_interpreter.gd"
)

var interpreter

var output: RichTextLabel
var command_input: LineEdit
var prompt: Label

var history: Array[String] = []
var history_index: int = 0


func initialize(filesystem, atmosphere) -> void:
    interpreter = Interpreter.new(
        filesystem, atmosphere
    )

    size_flags_vertical = Control.SIZE_EXPAND_FILL
    size_flags_horizontal = Control.SIZE_EXPAND_FILL

    add_theme_constant_override("separation", 8)

    var panel := PanelContainer.new()

    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var style := StyleBoxFlat.new()

    style.bg_color = Color("#0c1016")
    style.set_corner_radius_all(6)
    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 12
    style.content_margin_bottom = 12

    panel.add_theme_stylebox_override("panel", style)

    add_child(panel)

    var scroll := ScrollContainer.new()

    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    panel.add_child(scroll)

    var layout := VBoxContainer.new()

    layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    layout.add_theme_constant_override("separation", 0)

    scroll.add_child(layout)

    output = RichTextLabel.new()

    output.bbcode_enabled = false
    output.scroll_following = true
    output.selection_enabled = true

    output.fit_content = true
    output.scroll_active = false
    output.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

    var terminal_font := SystemFont.new()
    terminal_font.font_names = PackedStringArray([
        "DejaVu Sans Mono",
        "Liberation Mono",
        "monospace"
    ])

    output.add_theme_font_override(
        "normal_font", terminal_font
    )

    output.add_theme_font_size_override(
        "normal_font_size", 15
    )

    layout.add_child(output)

    var input_row := HBoxContainer.new()
    layout.add_child(input_row)

    prompt = Label.new()

    prompt.text = interpreter.get_prompt()

    prompt.add_theme_font_override(
        "font", terminal_font
    )

    prompt.add_theme_color_override(
        "font_color", Color("#8ed6ab")
    )

    input_row.add_child(prompt)

    command_input = LineEdit.new()

    command_input.size_flags_horizontal = (
        Control.SIZE_EXPAND_FILL
    )

    command_input.add_theme_font_override(
        "font", terminal_font
    )

    command_input.placeholder_text = ""

    command_input.flat = true

    command_input.add_theme_stylebox_override(
        "normal", StyleBoxEmpty.new()
    )

    command_input.add_theme_stylebox_override(
        "focus", StyleBoxEmpty.new()
    )

    command_input.add_theme_font_size_override(
        "font_size", 15
    )

    prompt.add_theme_font_size_override(
        "font_size", 15
    )

    command_input.add_theme_color_override(
        "caret_color", Color("#d1d9e5")
    )

    command_input.caret_blink = true

    output.resized.connect(
        func():
            scroll.ensure_control_visible.call_deferred(
                command_input
            )
    )

    command_input.text_submitted.connect(
        submit_command
    )

    command_input.gui_input.connect(
        on_command_input
    )

    input_row.add_child(command_input)

    output.add_text(
        "Terminal iniciado.\n"
        + "Digite help para começar.\n\n"
    )

    command_input.grab_focus.call_deferred()


func submit_command(line: String) -> void:
    line = line.strip_edges()

    if line.is_empty():
        return

    history.append(line)
    history_index = history.size()

    if line == "clear":
        output.clear()
    else:
        output.push_color(Color("#8ed6ab"))

        output.add_text(
            interpreter.get_prompt()
            + " " + line + "\n"
        )

        output.pop()

        var result: String = interpreter.execute(line)

        if not result.is_empty():
            output.add_text(result + "\n")

    prompt.text = interpreter.get_prompt()

    command_input.clear()
    command_input.grab_focus()


func on_command_input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return

    if not event.pressed:
        return

    if event.keycode == KEY_UP:
        history_index = maxi(0, history_index - 1)

        if not history.is_empty():
            command_input.text = history[history_index]

        command_input.caret_column = command_input.text.length()
        command_input.accept_event()

    elif event.keycode == KEY_DOWN:
        history_index = mini(
            history.size(), history_index + 1
        )

        if history_index == history.size():
            command_input.clear()
        else:
            command_input.text = history[history_index]

        command_input.caret_column = command_input.text.length()
        command_input.accept_event()
