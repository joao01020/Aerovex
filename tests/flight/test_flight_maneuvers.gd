extends SceneTree
const Maneuvers = preload("res://scripts/flight/flight_maneuvers.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> void:
    if ok:
        passed += 1
        print("PASS: ", label)
    else:
        failed += 1
        printerr("FAIL: ", label)

func tick(m: RefCounted, pitch: float, throttle: float = 0.0,
        speed: float = 8.0, dt: float = 0.1, enabled: bool = true,
        connected: bool = false, hardware: bool = false,
        altitude: float = 30.0, heading: Vector3 = Vector3.FORWARD) -> void:
    m.update(dt, enabled, pitch, throttle, speed, heading, connected, hardware, altitude, -20.0, 150.0)

func climb(m: RefCounted, hardware: bool = false) -> void:
    tick(m, 1.0, 0.0, 8.0, 0.1, true, hardware, hardware)
    tick(m, -1.0, 0.0, 8.0, 0.1, true, hardware, hardware)
    tick(m, 0.0, 0.0, 6.0, 0.1, true, hardware, hardware)
    tick(m, -1.0, 0.0, 5.0, 0.1, true, hardware, hardware)

func dive(m: RefCounted) -> void:
    for pitch in [1.0, -1.0, 1.0, -1.0]:
        tick(m, pitch, -1.0)

func run() -> void:
    var m := Maneuvers.new()
    tick(m, 1.0, 1.0)
    check(m.mode == Maneuvers.Mode.NONE, "Ordinary forward + climb stays normal")
    m.reset()
    tick(m, -1.0)
    for i in range(5):
        tick(m, -1.0)
    check(m.mode == Maneuvers.Mode.NONE, "Held stick is not double tap")
    m.reset()
    tick(m, -1.0, 0.0, 0.0)
    tick(m, 0.0, 0.0, 0.0)
    tick(m, -1.0, 0.0, 0.0)
    check(m.mode == Maneuvers.Mode.NONE, "Double back from rest does not climb")
    m.reset()
    tick(m, -1.0)
    tick(m, 0.0, 0.0, 8.0, 0.6)
    tick(m, -1.0)
    check(m.mode == Maneuvers.Mode.NONE, "Expired gesture does not climb")
    m.reset()
    climb(m)
    check(m.mode == Maneuvers.Mode.WALL_CLIMB, "Two back strokes trigger wall climb")
    check(is_equal_approx(m.vertical_input(0.0), 1.0), "Climb continues with neutral throttle")
    check(is_equal_approx(m.vertical_input(0.5), 0.5), "Analog climb control preserved")
    for i in range(5):
        tick(m, 0.0)
    var up: Vector3 = m.target_up(Vector3.UP)
    check(up.z > 0.89 and absf(up.y - cos(deg_to_rad(65.0))) < 0.01, "Nose up 65 degrees")
    var brake: Vector3 = m.braking_acceleration(Vector3(0.2, 9.0, -0.1), 0.1)
    check((Vector3(0.2, 0.0, -0.1) + brake * 0.1).length() < 0.0001, "Braking cannot overshoot zero")
    check(m.braking_acceleration(Vector3(0, 10, -30), 0.016).length() <= 16.01, "High speed brake bounded")
    tick(m, 0.0, -1.0)
    check(m.mode == Maneuvers.Mode.NONE, "Opposite throttle cancels climb")
    climb(m)
    check(m.mode == Maneuvers.Mode.NONE, "Cooldown blocks immediate reactivation")
    m.reset()
    dive(m)
    check(m.mode == Maneuvers.Mode.POWER_DIVE, "Down + F B F B triggers dive")
    for i in range(5):
        tick(m, 0.0, -1.0)
    up = m.target_up(Vector3.UP)
    check(up.z < -0.92 and absf(up.y - cos(deg_to_rad(70.0))) < 0.01, "Nose down 70 degrees")
    check(is_equal_approx(m.vertical_input(-1.0), -1.0), "Full descent preserved")
    tick(m, 0.0, 0.0)
    check(m.mode == Maneuvers.Mode.NONE, "Releasing descent cancels dive")
    m.reset()
    for pitch in [1.0, -1.0, 1.0, -1.0]:
        tick(m, pitch, 0.0, 0.0)
    check(m.mode == Maneuvers.Mode.NONE, "Alternation without throttle cannot dive")
    m.reset()
    climb(m, true)
    check(m.mode == Maneuvers.Mode.WALL_CLIMB, "ESP32 axes use same recognition")
    tick(m, 0.0, 0.0, 8.0, 0.1, true, false)
    check(m.mode == Maneuvers.Mode.NONE, "Disconnect cancels hardware climb")
    m.reset()
    climb(m)
    tick(m, 0.0, 0.0, 8.0, 0.1, false)
    check(m.mode == Maneuvers.Mode.NONE and m.blend == 0.0, "Normal mode / lost controls resets maneuver")
    m.reset()
    climb(m)
    tick(m, 0.0, 0.0, 8.0, 0.1, true, false, false, 149.7)
    check(m.mode == Maneuvers.Mode.NONE, "Altitude limit cancels climb")
    m.reset()
    dive(m)
    tick(m, 0.0, -1.0, 8.0, 0.1, true, false, false, -19.6)
    check(m.mode == Maneuvers.Mode.NONE, "Lower altitude cancels dive")
    m.reset()
    climb(m)
    tick(m, 0.0, 0.0, 8.0, 12.1)
    check(m.mode == Maneuvers.Mode.NONE, "Maneuver has bounded duration")
    print("RESULT: ", passed, " PASS, ", failed, " FAIL")
    quit(0 if failed == 0 else 1)
