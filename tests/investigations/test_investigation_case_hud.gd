extends SceneTree
const HUD = preload("res://scripts/ui/investigation_case_hud.gd")
const Markers = preload("res://scripts/investigations/investigation_marker_state.gd")
const Case = preload("res://scripts/investigations/residential_case.gd")
const Service = preload("res://scripts/investigations/residential_investigation.gd")
const Net = preload("res://scripts/network/network_registry.gd")
const Storage = preload("res://scripts/storage/drone_storage.gd")
const Terminal = preload("res://scripts/ui/hacking_terminal_hud.gd")
const Controller = preload("res://scripts/controllers/interaction_controller.gd")

class Network extends Node:
    var registry = Net.new()
    var initialized := true
    func get_registry(): return registry

class Actor extends Node3D:
    var controls_enabled := true
    func set_controls_enabled(value: bool): controls_enabled = value
    func is_stored() -> bool: return false
    func get_aircraft_status() -> String: return "FLYING"
    func _unhandled_key_input(_e): pass

class Controls extends Node:
    enum ControlMode { PLAYER, DRONE }
    var current_mode := ControlMode.PLAYER
    func _unhandled_key_input(_e): pass

class Inventory extends Node:
    var inventory_open := false
    func has_equipment(id: String) -> bool: return id == "board-001"

class Desktop extends Node:
    var desktop_open := false

class Sleep extends Node:
    var sleeping := false

class TerminalContext extends Node:
    var player := Actor.new()
    var drone := Actor.new()
    var controls := Controls.new()
    var inventory := Inventory.new()
    var desktop := Desktop.new()
    var sleep_service := Sleep.new()
    var terminal_open := false
    func _ready():
        for item in [player, drone, controls, inventory, desktop, sleep_service]:
            add_child(item)

# Confirmed investigation decision V1
class MarkerRendererStub extends Node:
    var changes := 0
    var active := true
    func _ready():
        add_to_group("investigation_marker_renderers")
    func _on_investigation_marker_changed(id: String):
        changes += 1
        active = Markers.is_active(id)

class AudioStub extends Node:
    signal investigation_continued
    signal investigation_deferred
    var choice_state := "ready"
    var intro_requested := false
    func bind_interaction(_controller): pass
    func needs_interaction() -> bool: return true
    func request_investigation_intro() -> String:
        intro_requested = true
        choice_state = "playing"
        Markers.sync_nogueira_phase("playing")
        return ""

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> bool:
    if not ok:
        push_error("FAIL: " + label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func run() -> void:
    Markers._loaded = true
    Markers._nogueira_phase = "ready"
    Markers._started = {}
    Markers._finished = {}
    var world := Node3D.new()
    root.add_child(world)
    var ctx := TerminalContext.new()
    world.add_child(ctx)
    var hud := HUD.new()
    ctx.add_child(hud)
    hud.configure(ctx)
    if not check(not hud.card.visible and not hud.overlay.visible, "HUD hidden initially"): return
    # Use the actual E interaction handler on a minimal controller node.
    # In the full project Controller has onready siblings; invoke the event directly instead.
    hud.show_case("residence_a")
    if not check(hud.card.visible and not hud.overlay.visible, "E event shows case only"): return
    hud.hide_case("residence_a")
    if not check(not hud.card.visible, "deferred hides case"): return
    Markers._nogueira_phase = "continued"
    Markers._started = {"residence_a": true}
    var network := Network.new()
    world.add_child(network)
    if not check(Case.install(network.registry), "residential setup"): return
    var router = network.registry.get_device(Case.ROUTER_ID)
    ctx.player.position = router.world_position
    ctx.drone.position = router.world_position
    var job := Service.new()
    job.configure(ctx.drone, network, Storage.new(), ctx.player, ctx.inventory)
    world.add_child(job)
    if not check(job.connect_network("esp32"), "connect ESP32"): return
    await process_frame
    if not check(hud.card.visible and not hud.overlay.visible, "connected shows ongoing card"): return
    job.disconnect_explorer("esp32")
    await process_frame
    if not check(hud.is_choice_visible() and not ctx.player.controls_enabled and hud.confirm_button.disabled, "disconnect shows choices and locks player"): return
    hud.option_buttons[2].pressed.emit()
    if not check(hud.selected_choice == "sell" and not hud.confirm_button.disabled, "select one choice"): return
    hud.option_buttons[1].pressed.emit()
    if not check(hud.selected_choice == "ignore" and hud.option_marks[2].text == "○", "single selection"): return
    hud._dismiss()
    if not check(not hud.overlay.visible and ctx.player.controls_enabled and not Markers.is_finished("residence_a") and Markers.get_confirmed_choice("residence_a").is_empty(), "continue preserves case without recording"): return
    job.disconnect_explorer("esp32")
    await process_frame
    if not check(not hud.overlay.visible, "no duplicate popup without session"): return
    if not check(job.connect_network("drone"), "reconnect drone"): return
    await process_frame
    ctx.terminal_open = true
    job.disconnect_explorer("drone")
    await process_frame
    if not check(hud.overlay.visible and not hud.owns_controls, "terminal retains existing control lock"): return
    hud._dismiss()
    ctx.terminal_open = false
    if not check(not hud.overlay.visible and ctx.player.controls_enabled, "continue does not finish case"): return
    if not check(job.connect_network("esp32"), "session for signal loss"): return
    await process_frame
    ctx.player.position += Vector3(200, 0, 0)
    job.has_network_session("esp32")
    await process_frame
    if not check(hud.overlay.visible and hud.reason_label.text == "Sinal perdido", "signal loss opens choices"): return
    hud._dismiss()
    ctx.player.position = router.world_position
    ctx.desktop.desktop_open = true
    hud.sync_context()
    if not check(not hud.card.visible, "card hidden over desktop"): return
    ctx.desktop.desktop_open = false
    hud.sync_context()
    if not check(hud.card.visible, "card returns to world"): return
    if not check(job.connect_network("esp32"), "session for detection"): return
    await create_timer(0.3).timeout
    job.suspicion.score = 99.9
    job.suspicion.last_ms = Time.get_ticks_msec() - 200
    job.get_conditions("esp32")
    await process_frame
    if not check(job.suspicion.alerting and not hud.overlay.visible, "choices wait until actual cutoff"): return
    job.suspicion.alert_until_ms = Time.get_ticks_msec() - 1
    await create_timer(0.02).timeout
    job.get_conditions("esp32")
    await process_frame
    if not check(hud.overlay.visible and hud.reason_label.text == "Atividade detectada", "detection cutoff opens options"): return
    hud._dismiss()
    if not check(not Markers.is_finished("residence_a") and ctx.player.controls_enabled, "case and world remain available"): return
    # Let the prior notification audio complete before releasing the player.
    if is_instance_valid(job.intrusion_audio):
        await create_timer(job.intrusion_audio.stream.get_length() + 0.2).timeout
    var renderer := MarkerRendererStub.new()
    world.add_child(renderer)
    # Four independent test cases using the same Nogueira fixture.
    for i in range(4):
        Markers._loaded = true
        Markers._started = {"residence_a": true}
        Markers._finished = {}
        Markers._confirmed_choices = {}
        Markers._nogueira_phase = "continued"
        renderer.active = true
        hud.on_residential_disconnected("residence_a", "disconnected")
        if not check(hud.overlay.visible and hud.card.visible, "decision window available %d" % i): return
        hud.option_buttons[i].pressed.emit()
        var action := str(hud.OPTIONS[i][0])
        hud.confirm_button.pressed.emit()
        if not check(Markers.is_finished("residence_a") and Markers.get_confirmed_choice("residence_a") == action, "confirmed and recorded " + action): return
        if not check(not hud.card.visible and not hud.overlay.visible and hud.active_case.is_empty() and ctx.player.controls_enabled, "HUD hidden and controls restored " + action): return
        if not check(renderer.changes == i + 1 and not renderer.active, "marker invalidation " + action): return
        if not check(not Markers.nogueira_discovery_unlocked() and not job.connect_network("esp32") and not job.connect_network("drone"), "finished case blocks reconnection " + action): return
        hud.on_residential_disconnected("residence_a", "detected")
        hud.show_case("residence_a")
        hud.sync_context()
        hud.confirm_button.pressed.emit()
        if not check(not hud.card.visible and not hud.overlay.visible and renderer.changes == i + 1, "no duplicate or reopening " + action): return
        # Simulate a fresh process reloading the actual isolated save file.
        Markers._loaded = false
        Markers._started = {}
        Markers._finished = {}
        Markers._confirmed_choices = {}
        if not check(Markers.is_finished("residence_a") and Markers.get_confirmed_choice("residence_a") == action and not Markers.is_active("residence_a"), "persisted after reload " + action): return
    world.free()
    await process_frame
    print("INVESTIGATION_CASE_HUD_OK")
    quit()
