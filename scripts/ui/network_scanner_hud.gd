extends CanvasLayer

const NetworkScanner = preload(
    "res://scripts/network/network_scanner.gd"
)

const ACCENT := Color("#7fffd0")
const MUTED := Color("#94a3b8")
const WARNING := Color("#ffb347")
const BACKGROUND := Color(0.025, 0.06, 0.09, 0.94)

@onready var drone: Node3D = $"../Drone"
@onready var controls = $"../ControlManager"
@onready var service = $"../NetworkService"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"

var scanner := NetworkScanner.new()

var root: Control
var panel: PanelContainer

var hint_label: Label
var count_label: Label
var network_label: Label
var security_label: Label
var signal_label: Label
var signal_bar: ProgressBar
var distance_label: Label
var access_label: Label


func _ready() -> void:
    create_interface()

    scanner.results_updated.connect(
        refresh_interface
    )

    root.hide()
    panel.hide()

    print("[Scanner] Interface initialized.")


func can_use_scanner() -> bool:
    return (
        controls.current_mode == controls.ControlMode.DRONE
        and not drone.is_stored()
        and not desktop.desktop_open
        and not inventory.inventory_open
        and str(drone.call("get_aircraft_status")).to_upper()
            != "DESTROYED"
    )


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    if event.physical_keycode != KEY_H:
        return

    if not can_use_scanner():
        return

    if scanner.active:
        close_scanner()
    else:
        open_scanner()

    get_viewport().set_input_as_handled()


func open_scanner() -> void:
    scanner.start()

    hint_label.hide()
    panel.show()

    scanner.update(
        0.0,
        drone.global_position,
        service
    )


func close_scanner() -> void:
    scanner.stop()

    panel.hide()
    hint_label.show()


func _process(delta: float) -> void:
    if not can_use_scanner():
        if scanner.active:
            close_scanner()

        root.hide()
        return

    root.show()

    if not scanner.active:
        return

    scanner.update(
        delta,
        drone.global_position,
        service
    )


func create_interface() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hint_label = create_label(
        root,
        "[ H ] SCANNER DE REDE",
        14,
        ACCENT
    )

    hint_label.position = Vector2(20, 285)

    panel = PanelContainer.new()
    root.add_child(panel)

    panel.position = Vector2(20, 280)
    panel.custom_minimum_size = Vector2(280, 0)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style := StyleBoxFlat.new()

    style.bg_color = BACKGROUND
    style.border_color = Color(0.5, 1.0, 0.8, 0.35)
    style.set_border_width_all(1)

    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 10
    style.content_margin_bottom = 10

    panel.add_theme_stylebox_override(
        "panel",
        style
    )

    var content := VBoxContainer.new()

    content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_theme_constant_override("separation", 5)

    panel.add_child(content)

    create_label(
        content,
        "SCANNER DE REDE",
        16,
        ACCENT
    )

    count_label = create_label(
        content,
        "BUSCANDO REDES...",
        12,
        MUTED
    )

    network_label = create_label(
        content,
        "---",
        20,
        ACCENT
    )

    security_label = create_label(
        content,
        "---",
        13,
        MUTED
    )

    signal_label = create_label(
        content,
        "SINAL: 0%",
        16,
        ACCENT
    )

    signal_bar = ProgressBar.new()

    signal_bar.max_value = 100.0
    signal_bar.show_percentage = false
    signal_bar.custom_minimum_size.y = 5
    signal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var bar_background := StyleBoxFlat.new()
    bar_background.bg_color = Color("#26383d")

    var bar_fill := StyleBoxFlat.new()
    bar_fill.bg_color = ACCENT

    signal_bar.add_theme_stylebox_override(
        "background",
        bar_background
    )

    signal_bar.add_theme_stylebox_override(
        "fill",
        bar_fill
    )

    content.add_child(signal_bar)

    distance_label = create_label(
        content,
        "DISTÂNCIA: ---",
        13,
        MUTED
    )

    access_label = create_label(
        content,
        "AGUARDANDO SINAL",
        13,
        WARNING
    )

    create_label(
        content,
        "[ H ] Fechar scanner",
        12,
        MUTED
    )


func refresh_interface() -> void:
    var results := scanner.get_results()

    count_label.text = (
        "REDES DETECTADAS: %d" % results.size()
    )

    if results.is_empty():
        network_label.text = "NENHUMA REDE"
        security_label.text = "Procurando sinal..."
        signal_label.text = "SINAL: 0%"
        signal_bar.value = 0
        distance_label.text = "DISTÂNCIA: ---"

        set_access_status(
            "AGUARDANDO SINAL",
            WARNING
        )

        return

    var network: Dictionary = results[0]

    network_label.text = str(
        network["network_name"]
    )

    if network["security"] == "open":
        security_label.text = "Rede aberta"
    else:
        security_label.text = "Rede protegida"

    var strength: float = network["signal_percentage"]

    signal_label.text = "SINAL: %.0f%%" % strength
    signal_bar.value = strength

    distance_label.text = (
        "DISTÂNCIA: %.1f m" % network["distance"]
    )

    if network["accessible"]:
        set_access_status(
            "SINAL SUFICIENTE PARA ACESSO",
            ACCENT
        )
    elif strength >= 40.0:
        set_access_status(
            "ACESSO DIRETO INDISPONÍVEL",
            WARNING
        )
    else:
        set_access_status(
            "SINAL INSUFICIENTE",
            WARNING
        )


func set_access_status(
    message: String,
    color: Color
) -> void:
    access_label.text = message

    access_label.add_theme_color_override(
        "font_color",
        color
    )


func create_label(
    parent: Control,
    content: String,
    font_size: int,
    color: Color
) -> Label:
    var label := Label.new()

    label.text = content
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_color_override(
        "font_color",
        color
    )

    label.add_theme_font_size_override(
        "font_size",
        font_size
    )

    parent.add_child(label)

    return label
