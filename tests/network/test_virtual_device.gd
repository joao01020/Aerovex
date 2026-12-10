extends SceneTree

const VirtualDevice = preload(
    "res://scripts/network/virtual_device.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        push_error("[FAIL] " + description)


func run_tests() -> void:
    var origin := Vector3(0, 16, 0)

    var device := VirtualDevice.new(
        "device-001",
        "Test device",
        VirtualDevice.DeviceType.WIFI_ROUTER,
        origin,
        10.0
    )

    check(device.is_valid(), "Valid device")
    check(device.is_operational(), "Operational by default")

    check(
        device.device_id == "device-001",
        "Device identifier"
    )

    check(
        device.display_name == "Test device",
        "Device display name"
    )

    check(
        device.device_type
        == VirtualDevice.DeviceType.WIFI_ROUTER,
        "Device type"
    )

    check(
        device.world_position == origin,
        "World position"
    )

    check(
        is_equal_approx(
            device.get_distance(origin),
            0.0
        ),
        "Distance at origin"
    )

    check(
        is_equal_approx(
            device.get_distance(Vector3(3, 20, 0)),
            5.0
        ),
        "Three-dimensional distance"
    )

    check(
        is_equal_approx(
            device.get_signal_strength(origin),
            1.0
        ),
        "Maximum signal"
    )

    check(
        is_equal_approx(
            device.get_signal_strength(
                origin + Vector3(5, 0, 0)
            ),
            0.5
        ),
        "Signal attenuation"
    )

    check(
        is_equal_approx(
            device.get_signal_percentage(
                origin + Vector3(2, 0, 0)
            ),
            80.0
        ),
        "Signal percentage"
    )

    check(
        device.get_signal_strength(
            origin + Vector3(10, 0, 0)
        ) == 0.0,
        "Signal at coverage boundary"
    )

    check(
        device.get_signal_strength(
            origin + Vector3(20, 0, 0)
        ) == 0.0,
        "Signal outside coverage"
    )

    check(
        device.get_signal_strength(Vector3.ZERO) == 0.0,
        "Ground level outside coverage"
    )

    check(
        device.is_in_range(
            origin + Vector3(9, 0, 0)
        ),
        "Device detectable inside coverage"
    )

    check(
        not device.is_in_range(
            origin + Vector3(10, 0, 0)
        ),
        "Device not detectable at boundary"
    )

    check(
        device.can_access(
            origin + Vector3(5, 0, 0)
        ),
        "Access with sufficient signal"
    )

    check(
        device.can_access(
            origin + Vector3(6, 0, 0)
        ),
        "Access at minimum signal"
    )

    check(
        not device.can_access(
            origin + Vector3(7, 0, 0)
        ),
        "Access blocked by weak signal"
    )

    check(
        not device.can_access(origin, -0.1),
        "Negative signal threshold rejected"
    )

    check(
        not device.can_access(origin, 0.0),
        "Zero signal threshold rejected"
    )

    check(
        not device.can_access(origin, 1.1),
        "Excessive signal threshold rejected"
    )

    check(
        not device.can_access(origin, NAN),
        "Non-finite threshold rejected"
    )

    check(
        device.get_signal_strength(
            Vector3(INF, 0, 0)
        ) == 0.0,
        "Invalid observer position rejected"
    )

    var power_events: Array[bool] = []

    device.power_changed.connect(
        func(value: bool) -> void:
            power_events.append(value)
    )

    device.set_power(false)

    check(
        not device.is_operational(),
        "Powered-off device not operational"
    )

    check(
        device.get_signal_strength(origin) == 0.0,
        "Powered-off device has no signal"
    )

    check(
        not device.can_access(origin),
        "Powered-off device cannot be accessed"
    )

    check(
        power_events.size() == 1,
        "Power change signal emitted"
    )

    device.set_power(false)

    check(
        power_events.size() == 1,
        "Repeated power state is idempotent"
    )

    device.set_power(true)

    check(
        device.is_operational(),
        "Power restored"
    )

    check(
        power_events.size() == 2,
        "Power restoration signal emitted"
    )

    var position_events: Array[Vector3] = []

    device.position_changed.connect(
        func(value: Vector3) -> void:
            position_events.append(value)
    )

    var new_position := Vector3(5, 16, 0)

    check(
        device.update_position(new_position),
        "Position update accepted"
    )

    check(
        device.world_position == new_position,
        "Position updated"
    )

    check(
        position_events.size() == 1,
        "Position change signal emitted"
    )

    device.update_position(new_position)

    check(
        position_events.size() == 1,
        "Repeated position is idempotent"
    )

    check(
        not device.update_position(Vector3(NAN, 0, 0)),
        "Invalid position rejected"
    )

    check(
        device.world_position == new_position,
        "Valid position preserved"
    )

    var invalid_device := VirtualDevice.new()

    check(
        not invalid_device.is_valid(),
        "Empty device rejected"
    )

    invalid_device = VirtualDevice.new(
        "invalid",
        "Invalid range",
        VirtualDevice.DeviceType.GENERIC,
        origin,
        0.0
    )

    check(
        not invalid_device.is_valid(),
        "Zero coverage rejected"
    )

    invalid_device.signal_range = -10.0

    check(
        not invalid_device.is_valid(),
        "Negative coverage rejected"
    )

    invalid_device.signal_range = INF

    check(
        not invalid_device.is_valid(),
        "Infinite coverage rejected"
    )

    var information := device.get_information()

    check(
        information["id"] == "device-001",
        "Information contains identifier"
    )

    check(
        information["position"] == new_position,
        "Information contains position"
    )

    check(
        information["operational"] == true,
        "Information contains operational state"
    )

    check(
        information.size() == 7,
        "Complete information structure"
    )

    print("")
    print("===== VIRTUAL DEVICE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
