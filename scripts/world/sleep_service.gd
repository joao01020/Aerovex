extends CanvasLayer

const NocturnalFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const NIGHT_REAL_SECONDS := 2400.0
const PLAYABLE_NIGHT_HOURS := 7.0

const NightCycle = preload(
    "res://scripts/world/night_cycle.gd"
)

signal sleep_started
signal sleep_finished(current_night: int)

@onready var atmosphere = $"../Atmosphere"
@onready var controls = $"../ControlManager"
@onready var player = $"../Player"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"

var night_cycle := NightCycle.new()
var sleeping: bool = false

const FATIGUE_RETURN_HOUR := 5.5
const FORCED_SLEEP_HOUR := 6.0
const STREET_REST_QUALITY := 0.65

var forced_sleep_enabled := (
    NocturnalFeatures.enabled("player-fatigue")
    and NocturnalFeatures.enabled("player-forced-sleep")
)

var forced_rest := false
var dawn_pending := false
var fatigue_return_requested := false

var nocturnal_timer: Timer

@onready var drone = $"../Drone"


var overlay: ColorRect
var subtitle: Label


func _ready() -> void:
    layer = 100

    add_to_group("sleep_service")

    create_interface()

    atmosphere.cycle_duration = 86400.0

    if NocturnalFeatures.enabled("nocturnal-time-scale"):
        atmosphere.cycle_duration = (
            NIGHT_REAL_SECONDS * 24.0
            / PLAYABLE_NIGHT_HOURS
        )

    atmosphere.current_hour = night_cycle.get_wake_hour()
    atmosphere.time_paused = false
    atmosphere.update_atmosphere()

    atmosphere.set_process_unhandled_key_input(false)

    if forced_sleep_enabled:
        nocturnal_timer = Timer.new()
        nocturnal_timer.name = "NocturnalTimer"
        nocturnal_timer.wait_time = 0.25
        nocturnal_timer.timeout.connect(
            update_nocturnal_cycle
        )

        add_child(nocturnal_timer)
        nocturnal_timer.start()

        print("[NocturnalCycle] Enabled")

    print("[Sleep] Service initialized.")


func can_sleep() -> bool:
    return (
        not sleeping
        and controls.current_mode == controls.ControlMode.PLAYER
        and player.controls_enabled
        and not desktop.desktop_open
        and not inventory.inventory_open
    )


func request_sleep() -> bool:
    if not can_sleep():
        return false

    forced_rest = false
    sleeping = true

    call_deferred("perform_sleep")

    return true


func perform_sleep() -> void:
    var previous_input_state: bool = (
        controls.is_processing_unhandled_key_input()
    )

    controls.set_process_unhandled_key_input(false)

    player.set_controls_enabled(false)

    atmosphere.time_paused = true

    sleep_started.emit()

    overlay.color = Color(0, 0, 0, 0)
    overlay.show()

    subtitle.hide()

    var fade_in := create_tween()

    fade_in.tween_property(
        overlay,
        "color:a",
        1.0,
        0.8
    )

    await fade_in.finished

    var market_sleep_hours: float = fposmod(
        night_cycle.get_wake_hour()
        - atmosphere.current_hour,
        24.0
    )

    if is_zero_approx(market_sleep_hours):
        market_sleep_hours = 24.0

    var charging_telemetry := get_node_or_null(
        "../Telemetry"
    )

    if is_instance_valid(charging_telemetry):
        if charging_telemetry.has_method(
            "advance_drone_charging"
        ):
            charging_telemetry.call(
                "advance_drone_charging",
                market_sleep_hours * 3600.0
            )

    var finance = get_node_or_null("../FinanceService")

    if is_instance_valid(finance):
        var updates: int = finance.advance_market_time(
            market_sleep_hours * 3600.0
        )

        print(
            "[Market] Sleep simulation: %.2f hours"
            % market_sleep_hours,
            " | Updates: ", updates
        )


    atmosphere.current_hour = night_cycle.get_wake_hour()
    atmosphere.time_paused = false
    atmosphere.update_atmosphere()

    var current_night := night_cycle.advance_night()

    if NocturnalFeatures.enabled("player-fatigue"):
        if player.has_method("restore_player_rest"):
            var quality := (
                STREET_REST_QUALITY if forced_rest
                else 1.0
            )

            player.call("restore_player_rest", quality)

            print("[Sleep] Rest quality: ", quality)

    subtitle.text = (
        "Você adormeceu de exaustão."
        if forced_rest
        else "Uma noite depois."
    )

    subtitle.show()

    await get_tree().create_timer(1.5).timeout

    subtitle.hide()

    var fade_out := create_tween()

    fade_out.tween_property(
        overlay,
        "color:a",
        0.0,
        0.8
    )

    await fade_out.finished

    overlay.hide()

    player.set_controls_enabled(true)

    controls.set_process_unhandled_key_input(
        previous_input_state
    )

    sleeping = false
    forced_rest = false
    dawn_pending = false
    fatigue_return_requested = false

    sleep_finished.emit(current_night)

    print("[Sleep] Night advanced: ", current_night)


func get_current_night() -> int:
    return night_cycle.get_current_night()


func create_interface() -> void:
    overlay = ColorRect.new()

    add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    overlay.color = Color.BLACK
    overlay.mouse_filter = Control.MOUSE_FILTER_STOP

    var center := CenterContainer.new()

    overlay.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    center.mouse_filter = Control.MOUSE_FILTER_IGNORE

    subtitle = create_label(
        center,
        "Uma noite depois.",
        28,
        Color("#e2e8f0")
    )

    overlay.hide()


func create_label(
    parent: Control,
    message: String,
    font_size: int,
    color: Color
) -> Label:
    var label := Label.new()

    label.text = message

    label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    label.add_theme_font_size_override(
        "font_size", font_size
    )

    label.add_theme_color_override(
        "font_color", color
    )

    parent.add_child(label)

    return label


func update_nocturnal_cycle() -> void:
    if sleeping:
        return

    var hour := float(atmosphere.current_hour)

    var elapsed := fposmod(
        hour - night_cycle.get_wake_hour(),
        24.0
    )

    # Preventive return before the sleep deadline.
    if elapsed >= 6.5:
        if drone.is_flying():
            if not fatigue_return_requested:
                fatigue_return_requested = bool(
                    drone.request_fatigue_return()
                )

    # Freeze the world clock at dawn.
    if elapsed >= 7.0 and not dawn_pending:
        dawn_pending = true

        atmosphere.current_hour = FORCED_SLEEP_HOUR
        atmosphere.time_paused = true
        atmosphere.update_atmosphere()

        print("[NocturnalCycle] Dawn limit reached")

    if not dawn_pending:
        return

    # Never advance the night while the drone
    # is still performing an unresolved flight.
    if not drone.fatigue_flight_resolved():
        return

    # Wait for existing interfaces to close normally.
    if desktop.desktop_open or inventory.inventory_open:
        return

    if controls.current_mode != controls.ControlMode.PLAYER:
        controls.activate_player()

    if not player.controls_enabled:
        return

    if not can_sleep():
        return

    forced_rest = true
    sleeping = true

    print("[Sleep] Involuntary rest requested")

    call_deferred("perform_sleep")
