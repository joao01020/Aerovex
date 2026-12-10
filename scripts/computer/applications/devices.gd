extends VBoxContainer

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

var manager

var device_list: ItemList
var details: RichTextLabel
var status_label: Label

var connect_button: Button
var disconnect_button: Button
var restart_button: Button

var selected_id: String = ""


func initialize(device_manager) -> void:
    manager = device_manager

    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

    var toolbar := HBoxContainer.new()
    add_child(toolbar)

    var title := Label.new()
    title.text = "Gerenciador de dispositivos"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 20)

    toolbar.add_child(title)
    toolbar.add_child(make_button("Atualizar", refresh))

    add_child(HSeparator.new())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 12)

    add_child(body)

    var sidebar := VBoxContainer.new()
    sidebar.custom_minimum_size.x = 220

    body.add_child(sidebar)

    var heading := Label.new()
    heading.text = "DISPOSITIVOS"
    heading.modulate = Color("#8294a6")

    sidebar.add_child(heading)

    device_list = ItemList.new()

    device_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    device_list.item_selected.connect(select_device)

    sidebar.add_child(device_list)

    body.add_child(VSeparator.new())

    var information := VBoxContainer.new()

    information.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    information.size_flags_vertical = Control.SIZE_EXPAND_FILL

    body.add_child(information)

    details = RichTextLabel.new()

    details.bbcode_enabled = false
    details.selection_enabled = true
    details.size_flags_vertical = Control.SIZE_EXPAND_FILL

    information.add_child(details)

    var actions := HBoxContainer.new()
    information.add_child(actions)

    connect_button = make_button("Conectar", connect_selected)
    disconnect_button = make_button("Desconectar", disconnect_selected)
    restart_button = make_button("Reiniciar", restart_selected)

    actions.add_child(connect_button)
    actions.add_child(disconnect_button)
    actions.add_child(restart_button)

    add_child(HSeparator.new())

    status_label = Label.new()
    status_label.modulate = Color("#8294a6")

    add_child(status_label)

    manager.changed.connect(refresh)

    refresh()


func make_button(text: String, action: Callable) -> Button:
    var button := Button.new()

    button.text = text

    DesktopTheme.style_button(button)
    button.pressed.connect(action)

    return button


func refresh() -> void:
    device_list.clear()

    var devices: Array[Dictionary] = manager.get_registered_devices()
    var connected: Array[Dictionary] = manager.get_connected_devices()

    for device in devices:
        var label: String = str(device["name"])

        if device["connected"]:
            label += " [USB]"

        var index := device_list.add_item(label)

        device_list.set_item_metadata(index, device["id"])

        if device["connected"]:
            device_list.set_item_custom_fg_color(
                index, Color("#79d5a4")
            )

        if device["id"] == selected_id:
            device_list.select(index)

    status_label.text = (
        str(connected.size())
        + " conectado(s) | "
        + str(devices.size())
        + " registrado(s)"
    )

    render_information()


func select_device(index: int) -> void:
    selected_id = str(device_list.get_item_metadata(index))

    render_information()


func render_information() -> void:
    details.clear()

    var device = manager.get_device(selected_id)

    connect_button.disabled = true
    disconnect_button.disabled = true
    restart_button.disabled = true

    if device == null:
        details.add_text(
            "Selecione um dispositivo para visualizar suas informações."
        )
        return

    var info: Dictionary = device.get_information()

    details.push_font_size(24)
    details.add_text(str(info["name"]) + "\n")
    details.pop()

    details.add_text("\n")

    details.push_color(
        Color("#79d5a4") if info["connected"]
        else Color("#8294a6")
    )

    details.add_text(
        "Conectado\n" if info["connected"]
        else "Desconectado\n"
    )

    details.pop()

    details.add_text("\n")

    add_property("Identificador", info["id"])
    add_property("Fabricante", info["manufacturer"])
    add_property("Tipo", info["type"])
    add_property("Porta", info["port"] if info["connected"] else "--")
    add_property("Firmware", info["firmware"])
    add_property("Baud rate", info["baud_rate"])

    if info.has("chip"):
        add_property("Microcontrolador", info["chip"])

    if info.has("cpu_mhz"):
        add_property("CPU", str(info["cpu_mhz"]) + " MHz")

    if info.has("flash_bytes"):
        add_property(
            "Flash",
            str(float(info["flash_bytes"]) / 1048576.0) + " MB"
        )

    if info.has("logic_voltage"):
        add_property(
            "Tensão lógica",
            str(info["logic_voltage"]) + " V"
        )

    if info.has("wifi"):
        add_property("Wi-Fi", "Sim" if info["wifi"] else "Não")

    if info.has("bluetooth"):
        add_property(
            "Bluetooth",
            "Sim" if info["bluetooth"] else "Não"
        )

    if info.has("restart_count"):
        add_property("Reinicializações", info["restart_count"])

    connect_button.disabled = device.connected
    disconnect_button.disabled = not device.connected

    restart_button.disabled = (
        not device.connected
        or not device.has_method("restart")
    )


func add_property(label: String, value) -> void:
    details.push_color(Color("#8294a6"))
    details.add_text(label + ": ")
    details.pop()

    details.add_text(str(value) + "\n")


func connect_selected() -> void:
    if manager.connect_device(selected_id):
        status_label.text = "Dispositivo conectado."
    else:
        status_label.text = "Falha na conexão."


func disconnect_selected() -> void:
    if manager.disconnect_device(selected_id):
        status_label.text = "Dispositivo desconectado."
    else:
        status_label.text = "Falha na desconexão."


func restart_selected() -> void:
    var device = manager.get_device(selected_id)

    if device == null:
        return

    if not device.has_method("restart"):
        return

    if device.restart():
        refresh()
        status_label.text = "Dispositivo reiniciado."
    else:
        status_label.text = "Falha ao reiniciar."
