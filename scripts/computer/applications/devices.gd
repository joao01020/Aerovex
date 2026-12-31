extends VBoxContainer

const USBData = preload(
    "res://scripts/storage/mission_usb_data.gd"
)

const DesktopTheme = preload(
    "res://scripts/computer/desktop_theme.gd"
)

var manager
var filesystem
var mission_service
var hacking_service

var transfer_button: Button

const DRONE_ID := "drone-001"

var device_list: ItemList
var details: RichTextLabel
var status_label: Label

var connect_button: Button
var disconnect_button: Button
var restart_button: Button

var selected_id: String = ""


func initialize(
    device_manager,
    fs = null,
    missions = null,
    hacking = null
) -> void:
    manager = device_manager
    filesystem = fs
    mission_service = missions
    hacking_service = hacking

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

    transfer_button = make_button(
        "Transferir para Downloads",
        transfer_selected
    )

    information.add_child(transfer_button)
    transfer_button.hide()

    residential_transfer_button = make_button(
        "Transferir evidências residenciais",
        _transfer_residential_selected
    )
    information.add_child(residential_transfer_button)
    residential_transfer_button.hide()
    rastro_usb_button = make_button("Transferir arquivos do Rastro", _transfer_rastro_usb_selected)
    information.add_child(rastro_usb_button)
    rastro_usb_button.hide()

    add_child(HSeparator.new())

    status_label = Label.new()
    status_label.modulate = Color("#8294a6")

    add_child(status_label)

    initialize_tutorial_highlights()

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
    rastro_usb_button.hide()
    rastro_usb_button.disabled = true
    residential_transfer_button.hide()
    residential_transfer_button.disabled = true
    details.clear()
    transfer_button.hide()
    transfer_button.disabled = true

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
    if info.get("storage_device", false):
        add_property(
            "Capacidade",
            "%.0f GB" % (
                float(info["capacity_bytes"]) / 1000000000.0
            )
        )
    else:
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

    connect_button.disabled = (
        device.connected
        or not manager.can_connect(selected_id)
    )
    disconnect_button.disabled = not device.connected

    restart_button.disabled = (
        not device.connected
        or not device.has_method("restart")
    )

    if selected_id == DRONE_ID:
        render_drone_storage(device)
    elif selected_id == USBData.DEVICE_ID:
        render_usb_storage(device)
    elif _is_residential_board(device):
        details.add_text("\nARMAZENAMENTO DE INVESTIGAÇÃO\n")
        if not device.connected or not manager.can_connect(selected_id):
            details.add_text("Conecte o ESP32 via USB.\n")
        elif hacking_service != null and filesystem != null:
            _render_residential_storage("esp32")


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


func render_drone_storage(device) -> void:
    details.add_text("\n")

    details.push_color(Color("#79d5a4"))
    details.add_text("ARMAZENAMENTO INTERNO\n")
    details.pop()

    if not manager.can_connect(DRONE_ID):
        details.add_text("Drone fora do inventário.\n")
        return

    if not device.connected:
        details.add_text("Conecte o drone via USB.\n")
        return

    if hacking_service == null or filesystem == null:
        return

    _render_residential_storage()

    if not hacking_service.operation.has_capture():
        details.add_text("Nenhum arquivo de missão disponível.\n")
        return

    var filename: String = (
        hacking_service.operation.get_filename()
    )

    if not hacking_service.storage.has_file(filename):
        details.add_text("Arquivo indisponível.\n")
        return

    add_property("Arquivo", filename)

    var destination := "/home/player/Downloads/" + filename

    if filesystem.exists(destination):
        details.add_text("Arquivo já presente em Downloads.\n")
        return

    transfer_button.show()
    transfer_button.disabled = mission_service == null


func transfer_selected() -> void:
    if selected_id == USBData.DEVICE_ID:
        transfer_usb_selected()
        return

    if selected_id != DRONE_ID:
        return

    if mission_service == null or filesystem == null:
        return

    var device = manager.get_device(DRONE_ID)

    if device == null:
        return

    var connected: bool = (
        device.connected
        and manager.can_connect(DRONE_ID)
        and manager.get_device_by_port(device.port) == device
    )

    var result: Dictionary = (
        mission_service.transfer_credential(
            filesystem,
            connected
        )
    )

    refresh()

    if result.get("success", false):
        status_label.text = "Arquivo transferido com sucesso."
        status_label.modulate = Color("#79d5a4")
    else:
        status_label.text = "Não foi possível transferir o arquivo."
        status_label.modulate = Color("#ffb347")
        print("[USB] Transfer rejected: ", result.get("error", "unknown"))


const TutorialHighlight = preload(
    "res://scripts/ui/tutorial_highlight.gd"
)

var drone_highlight: Panel
var connect_highlight: Panel
var transfer_highlight: Panel


func initialize_tutorial_highlights() -> void:
    drone_highlight = TutorialHighlight.new()
    device_list.add_child(drone_highlight)

    connect_highlight = TutorialHighlight.new()
    connect_highlight.attach_to(connect_button)

    transfer_highlight = TutorialHighlight.new()
    transfer_highlight.attach_to(transfer_button)


func _process(_delta: float) -> void:
    if not is_instance_valid(drone_highlight):
        return

    var tutorial = get_tree().get_first_node_in_group(
        "tutorial_service"
    )

    var highlight_drone := false
    var highlight_connect := false
    var highlight_transfer := false

    if tutorial != null and is_visible_in_tree():
        var step: int = tutorial.get_guidance_step()

        if step in [
            tutorial.Step.CONNECT_DRONE,
            tutorial.Step.TRANSFER_CAPTURE
        ]:
            var device = manager.get_device(DRONE_ID)

            if selected_id != DRONE_ID:
                for index in range(device_list.item_count):
                    if device_list.get_item_metadata(index) == DRONE_ID:
                        var rect := device_list.get_item_rect(index)

                        drone_highlight.position = rect.position
                        drone_highlight.size = rect.size

                        highlight_drone = true
                        break

            elif device != null and not device.connected:
                highlight_connect = not connect_button.disabled

            elif step == tutorial.Step.TRANSFER_CAPTURE:
                highlight_transfer = (
                    transfer_button.visible
                    and not transfer_button.disabled
                )

    if tutorial != null and is_visible_in_tree():
        var second_step: int = tutorial.get_mission_02_step()
        var steps = tutorial.Mission02Tutorial.Step

        if second_step == steps.SELECT_USB:
            for index in range(device_list.item_count):
                if device_list.get_item_metadata(index) == USBData.DEVICE_ID:
                    var rect := device_list.get_item_rect(index)

                    drone_highlight.position = rect.position
                    drone_highlight.size = rect.size

                    highlight_drone = true
                    break

        elif second_step == steps.CONNECT_USB:
            highlight_connect = not connect_button.disabled

        elif second_step == steps.TRANSFER_FILE:
            highlight_transfer = (
                transfer_button.visible
                and not transfer_button.disabled
            )

    drone_highlight.set_active(highlight_drone)
    connect_highlight.set_active(highlight_connect)
    transfer_highlight.set_active(highlight_transfer)


func render_usb_storage(device) -> void:
    details.add_text("\n")

    details.push_color(Color("#79d5a4"))
    details.add_text("ARMAZENAMENTO INTERNO\n")
    details.pop()

    if not device.connected:
        details.add_text("Conecte o pendrive via USB.\n")
        return

    add_property("Arquivo", USBData.FILENAME)
    add_property("Tipo", "Arquivo protegido")

    details.add_text("Visualização indisponível.\n")

    if filesystem == null:
        return

    if filesystem.exists(USBData.DOWNLOAD_PATH):
        details.add_text("Arquivo já transferido.\n")
        return

    transfer_button.show()
    transfer_button.disabled = (
        mission_service == null
        or not manager.can_connect(USBData.DEVICE_ID)
    )


func transfer_usb_selected() -> void:
    if mission_service == null or filesystem == null:
        return

    var device = manager.get_device(USBData.DEVICE_ID)

    if device == null:
        return

    var connected: bool = (
        device.connected
        and manager.can_connect(USBData.DEVICE_ID)
        and manager.get_device_by_port(device.port) == device
    )

    var result: Dictionary = (
        mission_service.transfer_mission_usb(
            filesystem,
            connected
        )
    )

    refresh()

    if result.get("success", false):
        status_label.text = "Arquivo transferido com sucesso."
        status_label.modulate = Color("#79d5a4")
    else:
        status_label.text = "Não foi possível transferir o arquivo."
        status_label.modulate = Color("#ffb347")

        print("[USB] Transfer rejected: ", result.get("error"))

var residential_transfer_button: Button

func _is_residential_board(device) -> bool:
    if device == null:
        return false
    return selected_id == "board-001" or str(device.get_information().get("chip", "")) == "ESP32"


func _render_residential_storage(source: String = "drone") -> void:
    _render_rastro_collected_storage(source)
    var service = hacking_service.get("residential")
    if service == null:
        return
    if int(service.state) == 3:
        details.add_text("Investigação residencial: arquivo transferido.\n")
    elif service.has_capture(source):
        add_property("Arquivo residencial", "residence_a_evidence.txt")
        residential_transfer_button.show()
        residential_transfer_button.disabled = filesystem.exists("/home/player/Downloads/residence_a_evidence.txt")

func _transfer_residential_selected() -> void:
    if filesystem == null or hacking_service == null:
        return
    var service = hacking_service.get("residential")
    var device = manager.get_device(selected_id)
    if service == null or device == null:
        return
    var source := "drone" if selected_id == DRONE_ID else "esp32"
    if source == "esp32" and not _is_residential_board(device):
        return
    var connected: bool = device.connected and manager.can_connect(selected_id) and manager.get_device_by_port(device.port) == device
    var result: Dictionary = service.transfer(filesystem, connected, source)
    refresh()
    if result.get("success", false):
        status_label.text = "Evidências transferidas para Downloads."
        status_label.modulate = Color("#79d5a4")
    else:
        status_label.text = str(result.get("error", "Falha na transferência."))
        status_label.modulate = Color("#ffb347")


var rastro_usb_button: Button

func _render_rastro_collected_storage(source: String) -> void:
    if filesystem == null or hacking_service == null:
        return
    var service = hacking_service.get("residential")
    var device = manager.get_device(selected_id)
    if service == null or device == null or not device.connected or not manager.can_connect(selected_id):
        return
    if manager.get_device_by_port(device.port) != device:
        return
    var files: Array = service.list_collected_files(source, filesystem)
    details.add_text("\n")
    details.push_color(Color("#7fffd0"))
    details.add_text("RASTRO · ARQUIVOS COLETADOS\n")
    details.pop()
    if files.is_empty():
        details.add_text("Nenhum arquivo coletado neste equipamento.\n")
        return
    var pending := 0
    for item in files:
        var path := str(item["path"])
        var status := str(item["status"])
        var label := "Pronto para transferir"
        if status == "downloaded":
            label = "Em Downloads"
        elif status == "conflict":
            label = "Conflito · arquivo existente preservado"
        else:
            pending += 1
        details.add_text(str(item["name"]) + " · " + label + "\n")
        details.push_color(Color("#8294a6"))
        details.add_text(path.trim_prefix("/home/player/Downloads/") + "\n")
        details.pop()
    rastro_usb_button.show()
    rastro_usb_button.text = "Transferir %d arquivo(s) do Rastro" % pending
    rastro_usb_button.disabled = pending == 0

func _transfer_rastro_usb_selected() -> void:
    if filesystem == null or hacking_service == null:
        return
    var service = hacking_service.get("residential")
    var device = manager.get_device(selected_id)
    if service == null or device == null:
        return
    var source := "drone" if selected_id == DRONE_ID else "esp32"
    if source == "esp32" and not _is_residential_board(device):
        return
    var connected: bool = device.connected and manager.can_connect(selected_id) and manager.get_device_by_port(device.port) == device
    var result: Dictionary = service.transfer_collected_files(filesystem, connected, source)
    refresh()
    var amount: int = result.get("transferred", []).size()
    if bool(result.get("success", false)):
        status_label.text = "%d arquivo(s) transferido(s) para Downloads/CasaDosNogueira." % amount
        status_label.modulate = Color("#79d5a4")
    else:
        status_label.text = "%d transferido(s). %s" % [amount, str(result.get("error", ""))]
        status_label.modulate = Color("#ffb347")

# Rastro selective USB transfer V1
