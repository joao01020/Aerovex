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

@onready var player: Node3D = get_node_or_null("../Player") as Node3D

var scanner := NetworkScanner.new()
var scan_observer: Node3D
var scanner_title: Label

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
    scanner.results_updated.connect(_sync_camera_world_icons)

    root.hide()
    panel.hide()

    print("[Scanner] Interface initialized.")


func get_scanner_observer() -> Node3D:
    if desktop.desktop_open or inventory.inventory_open:
        return null

    if controls.current_mode == controls.ControlMode.DRONE:
        if not drone.is_stored() and str(drone.call("get_aircraft_status")).to_upper() != "DESTROYED":
            return drone

    if controls.current_mode == controls.ControlMode.PLAYER:
        if is_instance_valid(player) and inventory.has_equipment("board-001"):
            return player

    return null


func can_use_scanner() -> bool:
    return is_instance_valid(get_scanner_observer())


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
    scan_observer = get_scanner_observer()

    if not is_instance_valid(scan_observer):
        return

    scanner_title.text = "RADAR / ESP32" if scan_observer == player else "RADAR / DRONE"

    scanner.start()
    hint_label.hide()
    panel.show()

    scanner.update(0.0, scan_observer.global_position, service)


func close_scanner() -> void:
    scanner.stop()
    scan_observer = null
    panel.hide()
    hint_label.show()


func _process(delta: float) -> void:
    var observer := get_scanner_observer()

    if not is_instance_valid(observer):
        if scanner.active:
            close_scanner()
        root.hide()
        return

    root.show()

    if scanner.active and scan_observer != observer:
        close_scanner()

    hint_label.text = "[ H ] RADAR ESP32" if observer == player else "[ H ] RADAR"

    if scanner.active:
        scanner.update(delta, observer.global_position, service)


func create_interface() -> void:
    root = Control.new()
    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hint_label = create_label(
        root,
        "[ H ] RADAR",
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

    scanner_title = create_label(
        content,
        "RADAR",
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

    _create_nogueira_device_list(content)

    create_label(
        content,
        "[ H ] Fechar Radar",
        12,
        MUTED
    )


func refresh_interface() -> void:
    var results := scanner.get_results()
    _refresh_nogueira_devices(results)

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

    if network["id"] == "residence_a_router":
        var unlocked := bool(network.get("investigation_unlocked", false))
        security_label.text = str(network.get("vulnerability", "")) if unlocked else "Investigação indisponível"
        if not unlocked:
            set_access_status(str(network.get("investigation_status", "")).to_upper(), WARNING)
        elif bool(network["accessible"]):
            set_access_status("SINAL SUFICIENTE PARA ACESSO", ACCENT)
        elif strength >= 40.0:
            set_access_status("ACESSO DIRETO INDISPONÍVEL", WARNING)
        else:
            set_access_status("SINAL INSUFICIENTE", WARNING)
        return

    if scan_observer == player:
        set_access_status(
            "SINAL SUFICIENTE" if strength >= 40.0 else "SINAL FRACO",
            ACCENT if strength >= 40.0 else WARNING
        )
        return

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

# Shared list from NetworkService, refreshed only by the existing scanner.
var nogueira_device_box: VBoxContainer
var nogueira_device_header: Label
var nogueira_device_rows: Array[Label] = []

func _create_nogueira_device_list(parent: Control) -> void:
    nogueira_device_box = VBoxContainer.new()
    nogueira_device_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    nogueira_device_box.add_theme_constant_override("separation", 3)
    parent.add_child(nogueira_device_box)
    nogueira_device_header = create_label(nogueira_device_box, "", 13, ACCENT)
    for i in range(3):
        var label := create_label(nogueira_device_box, "", 13, MUTED)
        label.hide()
        nogueira_device_rows.append(label)
    nogueira_device_box.hide()

func _refresh_nogueira_devices(results: Array) -> void:
    if not is_instance_valid(nogueira_device_box):
        return
    var residential: Dictionary = {}
    for result in results:
        if str(result.get("id", "")) == "residence_a_router":
            residential = result
            break
    nogueira_device_box.visible = not residential.is_empty()
    if residential.is_empty():
        return
    var unlocked := bool(residential.get("investigation_unlocked", false))
    var devices: Array = residential.get("residential_devices", [])
    if not unlocked:
        nogueira_device_header.text = "CasaDosNogueira | " + str(residential.get("investigation_status", ""))
    elif float(residential.get("signal", 0.0)) < 0.4:
        nogueira_device_header.text = "CasaDosNogueira | Aproxime-se da rede"
    else:
        nogueira_device_header.text = "CasaDosNogueira | %s | %d dispositivos" % [str(residential.get("vulnerability", "")), devices.size()]
    for i in range(nogueira_device_rows.size()):
        var row := nogueira_device_rows[i]
        row.visible = unlocked and i < devices.size()
        if not row.visible:
            continue
        var device: Dictionary = devices[i]
        var vulnerable := bool(device.get("accessible", false))
        var next_text := "%s\n%s  ·  %s" % [str(device.get("name", "")), str(device.get("ip", "")), "VULNERÁVEL" if vulnerable else "PROTEGIDO"]
        if row.text != next_text:
            row.text = next_text
            row.add_theme_color_override("font_color", WARNING if vulnerable else ACCENT)

# Nogueira device scanner V2

# Aerovex terminal design V1

# Aerovex scanner camera icons V1
const CameraWorldIcons = preload("res://scripts/ui/camera_world_icons.gd")
var _camera_world_icons: CameraWorldIcons
var _camera_surveillance_service: Object

func _sync_camera_world_icons() -> void:
    if not scanner.active or not is_instance_valid(scan_observer) or get_scanner_observer() != scan_observer:
        if is_instance_valid(_camera_world_icons):
            _camera_world_icons.clear_icons()
        return
    if not is_instance_valid(_camera_surveillance_service):
        var generator = get_node_or_null("../SurveillanceGenerator")
        if is_instance_valid(generator):
            _camera_surveillance_service = generator.get_surveillance()
    if not is_instance_valid(_camera_surveillance_service):
        if is_instance_valid(_camera_world_icons):
            _camera_world_icons.clear_icons()
        return
    if not is_instance_valid(_camera_world_icons):
        _camera_world_icons = CameraWorldIcons.new()
        _camera_world_icons.name = "CameraWorldIcons"
        add_child(_camera_world_icons)
    _camera_world_icons.synchronize(_camera_surveillance_service, scan_observer.global_position)
