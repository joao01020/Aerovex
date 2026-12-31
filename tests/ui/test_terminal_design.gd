extends SceneTree
const Terminal = preload("res://scripts/ui/hacking_terminal_hud.gd")
const Scanner = preload("res://scripts/ui/network_scanner_hud.gd")
const John = preload("res://scripts/hacking/john_hacked.gd")
const Explorer = preload("res://scripts/ui/residential_device_explorer.gd")

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> bool:
    if not ok:
        push_error("FAIL: " + label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func labels(node: Node) -> String:
    var text := ""
    if node is Label or node is Button:
        text += node.text + "\n"
    for child in node.get_children():
        text += labels(child)
    return text

func run() -> void:
    var terminal := Terminal.new()
    terminal.header = Label.new()
    terminal.add_child(terminal.header)
    terminal.content = VBoxContainer.new()
    terminal.add_child(terminal.content)
    terminal.registry.register_program(John.PROGRAM_ID, John.DISPLAY_NAME, John.DESCRIPTION, John.VERSION)
    terminal.registry.register_program("residence_trace", "Rastro", "Investigação residencial", "0.1.0")
    terminal.terminal_source = "esp32"
    terminal.show_programs()
    var text := labels(terminal.content)
    if not check("root@esp32:~$" in text and not "root@drone:~$" in text and "Rastro" in text and not "Vigia" in text, "ESP32 correct root and permitted app"): return
    terminal.terminal_source = "drone"
    terminal.show_programs()
    text = labels(terminal.content)
    if not check("root@drone:~$" in text and "Rastro" in text and "Vigia" in text, "drone correct root and both apps"): return
    terminal.show_introduction()
    if not check(terminal.header.text == "VIGIA / DOCUMENTAÇÃO", "Vigia documentation heading"): return
    if not check(John.DISPLAY_NAME == "Vigia", "program visible name changed"): return
    var scanner := Scanner.new()
    scanner.create_interface()
    if not check(scanner.scanner_title.text == "RADAR", "Radar visible title"): return
    scanner.free()
    terminal.free()
    print("TERMINAL_VISUAL_OK")
    quit()
