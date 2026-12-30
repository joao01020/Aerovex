extends Node

const HardwareTelemetry = preload(
    "res://scripts/hardware/hardware_telemetry.gd"
)

const TELEMETRY_INTERVAL_MS: int = 200

var telemetry := HardwareTelemetry.new()
var last_telemetry_ms: int = 0

signal connection_changed(connected: bool)
signal arm_requested
signal button_clicked

const PORT: int = 9876
const HOST: String = "127.0.0.1"
const TIMEOUT_MS: int = 300
const MAX_PACKETS: int = 128

var socket := PacketPeerUDP.new()

var connected: bool = false
var last_packet_ms: int = 0
var last_arm_events: int = -1

const CLICK_MAX_MS: int = 500

var button_pressed: bool = false
var button_pressed_at: int = -1


var yaw: float = 0.0
var throttle: float = 0.0
var roll: float = 0.0
var pitch: float = 0.0


func _ready() -> void:
    add_to_group("hardware_controller")

    var result := socket.bind(PORT, HOST)

    if result != OK:
        push_warning("[Hardware] UDP port unavailable.")
        set_process(false)
        return

    print("[Hardware] Listening on ", HOST, ":", PORT)


func _process(_delta: float) -> void:
    var now := Time.get_ticks_msec()

    if connected and now - last_packet_ms > TIMEOUT_MS:
        reset_connection()

    var processed := 0

    while socket.get_available_packet_count() > 0:
        if processed >= MAX_PACKETS:
            break

        processed += 1

        var packet := socket.get_packet()

        var data = JSON.parse_string(
            packet.get_string_from_utf8()
        )

        if data is Dictionary:
            receive_data(data)

            if connected:
                send_telemetry()



func receive_data(data: Dictionary) -> void:
    for axis in ["yaw", "throttle", "roll", "pitch"]:
        if not data.has(axis):
            return

        var value = data[axis]

        if not (value is float or value is int):
            return

        if not is_finite(float(value)):
            return

        if absf(float(value)) > 1.0:
            return

    var events = data.get("arm_events", -1)

    if not (events is float or events is int):
        return

    if not is_finite(float(events)):
        return

    if events < 0 or events > 2147483647:
        return

    if float(events) != floorf(float(events)):
        return

    var event_count := int(events)

    yaw = float(data["yaw"])
    throttle = float(data["throttle"])
    roll = float(data["roll"])
    pitch = float(data["pitch"])

    last_packet_ms = Time.get_ticks_msec()

    var pressed = data.get("button", false)

    if pressed is bool:
        update_button(pressed)


    if not connected:
        connected = true
        last_arm_events = event_count

        connection_changed.emit(true)

        print("[Hardware] Controller connected")
        return

    if event_count == last_arm_events + 1:
        arm_requested.emit()

    last_arm_events = event_count


func reset_connection() -> void:
    button_pressed = false
    button_pressed_at = -1

    connected = false

    yaw = 0.0
    throttle = 0.0
    roll = 0.0
    pitch = 0.0

    last_arm_events = -1

    connection_changed.emit(false)

    print("[Hardware] Controller disconnected")


func _exit_tree() -> void:
    socket.close()


func update_button(pressed: bool) -> void:
    if not connected:
        button_pressed = pressed
        button_pressed_at = -1
        return

    if pressed == button_pressed:
        return

    button_pressed = pressed

    if pressed:
        button_pressed_at = Time.get_ticks_msec()
        return

    if button_pressed_at < 0:
        return

    var duration := (
        Time.get_ticks_msec() - button_pressed_at
    )

    button_pressed_at = -1

    if duration <= CLICK_MAX_MS:
        button_clicked.emit()


func send_telemetry() -> void:
    var now := Time.get_ticks_msec()

    if now - last_telemetry_ms < TELEMETRY_INTERVAL_MS:
        return

    var world := get_parent().get_parent()

    var packet := telemetry.collect(world)

    if packet.is_empty():
        return

    var address := socket.get_packet_ip()
    var port := socket.get_packet_port()

    if socket.set_dest_address(address, port) != OK:
        return

    last_telemetry_ms = now

    socket.put_packet(packet.to_utf8_buffer())
