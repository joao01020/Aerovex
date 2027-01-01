extends CanvasLayer

var station: Node
var player: Node

var root: Control
var integrity_label: Label
var battery_label: Label
var balance_label: Label
var status_label: Label
var progress: ProgressBar
var full_button: Button
var emergency_button: Button

var previous_mouse_mode: int
var previous_controls := false

var refresh_timer: Timer


func _ready() -> void:
    layer = 25

    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var overlay := ColorRect.new()
    overlay.color = Color(0.02, 0.03, 0.05, 0.65)
    root.add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()
    root.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(460, 0)
    center.add_child(panel)

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#101922")
    style.border_color = Color("#354956")
    style.set_border_width_all(1)
    style.set_corner_radius_all(12)

    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 20
    style.content_margin_bottom = 20

    panel.add_theme_stylebox_override("panel", style)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 12)
    panel.add_child(layout)

    add_label(layout, "Manutenção do drone", 24)
    add_label(layout, "Bancada de eletrônica | DX-01", 13)

    layout.add_child(HSeparator.new())

    integrity_label = add_label(layout, "", 20)
    battery_label = add_label(layout, "", 16)
    balance_label = add_label(layout, "", 16)

    layout.add_child(HSeparator.new())

    status_label = add_label(layout, "", 15)

    progress = ProgressBar.new()
    progress.max_value = 100.0
    progress.custom_minimum_size.y = 18

    var track := StyleBoxFlat.new()
    track.bg_color = Color("#293944")
    track.set_corner_radius_all(5)

    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("#72c9a7")
    fill.set_corner_radius_all(5)

    progress.add_theme_stylebox_override("background", track)
    progress.add_theme_stylebox_override("fill", fill)

    layout.add_child(progress)

    full_button = add_button(
        layout,
        "Manutenção completa"
    )

    full_button.pressed.connect(
        request_repair.bind(false)
    )

    emergency_button = add_button(
        layout,
        "Reparo emergencial gratuito"
    )

    emergency_button.pressed.connect(
        request_repair.bind(true)
    )

    add_label(
        layout,
        "A manutenção não recarrega a bateria.",
        12
    )

    var close_button := add_button(layout, "Fechar")
    close_button.pressed.connect(close_panel)

    refresh_timer = Timer.new()
    refresh_timer.wait_time = 0.25
    refresh_timer.timeout.connect(refresh)
    add_child(refresh_timer)

    root.hide()


func add_label(
    parent: Control,
    message: String,
    font_size: int
) -> Label:
    var label := Label.new()
    label.text = message
    label.add_theme_font_size_override(
        "font_size", font_size
    )
    label.add_theme_color_override(
        "font_color", Color("#d5e0e8")
    )
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    parent.add_child(label)
    return label


func add_button(
    parent: Control,
    message: String
) -> Button:
    var button := Button.new()
    button.text = message
    button.custom_minimum_size.y = 42

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#24483e")
    style.set_corner_radius_all(7)

    button.add_theme_stylebox_override(
        "normal", style
    )

    var hover := style.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#326454")

    button.add_theme_stylebox_override(
        "hover", hover
    )

    parent.add_child(button)
    return button


func open_panel(source: Node) -> void:
    if root.visible:
        return

    station = source

    player = get_tree().current_scene.get_node_or_null(
        "Player"
    )

    if not is_instance_valid(player):
        return

    previous_mouse_mode = Input.mouse_mode
    previous_controls = bool(player.get("controls_enabled"))

    player.call("set_controls_enabled", false)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    root.show()
    refresh()
    refresh_timer.start()


func close_panel() -> void:
    if not root.visible:
        return

    refresh_timer.stop()
    root.hide()

    if is_instance_valid(player):
        player.call(
            "set_controls_enabled",
            previous_controls
        )

    Input.mouse_mode = previous_mouse_mode


func _input(event: InputEvent) -> void:
    if not is_instance_valid(root) or not root.visible:
        return

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_ESCAPE:
                close_panel()

            get_viewport().set_input_as_handled()


func refresh() -> void:
    if not is_instance_valid(station):
        close_panel()
        return

    var health := float(station.call("get_integrity"))

    integrity_label.text = "Integridade: %.1f%%" % health

    integrity_label.modulate = (
        Color("#e36b61") if health < 40.0
        else Color("#dfb45e") if health < 100.0
        else Color("#72c9a7")
    )

    var world := get_tree().current_scene
    var telemetry := world.get_node_or_null("Telemetry")

    if is_instance_valid(telemetry):
        battery_label.text = "Bateria: %d%%" % int(
            telemetry.call("get_charging_percentage")
        )
    else:
        battery_label.text = "Bateria: indisponível"

    var finance = station.get("finance")
    var balance: int = 0
    var cost := int(station.call("get_full_cost"))

    if is_instance_valid(finance):
        balance = int(finance.call("get_bank_balance"))

        balance_label.text = "Saldo bancário: " + str(
            finance.call("format_brl", balance)
        )

        full_button.text = (
            "Manutenção completa — Gratuito"
            if cost == 0
            else "Manutenção completa — " + str(
                finance.call("format_brl", cost)
            )
        )
    else:
        balance_label.text = "Saldo bancário: indisponível"
        full_button.text = "Manutenção completa — Gratuito"

    var timer := station.get("repair_timer") as Timer

    var active := (
        is_instance_valid(timer)
        and not timer.is_stopped()
    )

    progress.visible = active

    var owns := bool(station.call("owns_drone"))
    var aircraft = station.get("drone")

    var available := (
        owns
        and is_instance_valid(aircraft)
        and bool(aircraft.call("can_start_maintenance"))
    )

    full_button.disabled = (
        active or not available or balance < cost
    )

    emergency_button.visible = (
        bool(station.get("economy_enabled"))
        and health < 40.0
    )

    emergency_button.disabled = active or not available

    if active:
        progress.value = clampf(
            (1.0 - timer.time_left / timer.wait_time)
            * 100.0,
            0.0, 100.0
        )

        status_label.text = (
            "Manutenção em andamento — %d segundos"
            % int(ceil(timer.time_left))
        )

    elif not owns:
        status_label.text = "Recolha o drone primeiro."

    elif bool(aircraft.get("charging_connected")):
        status_label.text = "Desconecte o carregador."

    elif health >= 100.0:
        status_label.text = "Equipamento em perfeito estado."

    elif balance < cost:
        status_label.text = "Saldo insuficiente para reparo completo."

    else:
        status_label.text = "Equipamento aguardando manutenção."


func request_repair(emergency: bool) -> void:
    if not is_instance_valid(station):
        return

    station.call("request_panel_repair", emergency)
    refresh()
