extends CanvasLayer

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

var overlay: ColorRect
var subtitle: Label


func _ready() -> void:
    layer = 100

    add_to_group("sleep_service")

    create_interface()

    atmosphere.cycle_duration = 86400.0

    atmosphere.current_hour = night_cycle.get_wake_hour()
    atmosphere.time_paused = false
    atmosphere.update_atmosphere()

    atmosphere.set_process_unhandled_key_input(false)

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
