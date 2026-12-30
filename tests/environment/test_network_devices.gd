extends SceneTree

const WifiRouter = preload(
    "res://scripts/environment/props/wifi_router.gd"
)

const NetworkSwitch = preload(
    "res://scripts/environment/props/network_switch.gd"
)

var passed: int = 0
var total: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        print("[FAIL] ", label)


func run_tests() -> void:
    var router := WifiRouter.new()
    var network_switch := NetworkSwitch.new()

    root.add_child(router)
    root.add_child(network_switch)

    check(router.is_operational(), "Router operational")
    check(router.device_id == "router-001", "Router ID")
    check(router.led_materials.size() == 7, "Router LEDs")

    check(
        is_equal_approx(router.get_signal_strength(0), 1.0),
        "Maximum signal"
    )

    check(
        is_equal_approx(router.get_signal_strength(17.5), 0.5),
        "Half signal"
    )

    check(
        router.get_signal_strength(35) == 0.0,
        "Signal range boundary"
    )

    check(
        router.get_signal_strength(100) == 0.0,
        "Outside signal range"
    )

    check(
        router.get_signal_strength(INF) == 0.0,
        "Reject invalid distance"
    )

    router.set_power(false)

    check(not router.is_operational(), "Router offline")

    check(
        router.get_signal_strength(0) == 0.0,
        "Offline signal"
    )

    router.set_power(true)

    check(router.is_operational(), "Router restored")

    check(
        network_switch.device_id == "switch-001",
        "Switch ID"
    )

    check(
        network_switch.led_materials.size() == 25,
        "Switch LEDs"
    )

    check(
        network_switch.connected_ports.size() == 4,
        "Initial connections"
    )

    check(
        network_switch.connect_port(0, "server-001"),
        "Connect server"
    )

    check(
        not network_switch.connect_port(0, "server-002"),
        "Reject occupied port"
    )

    check(
        not network_switch.connect_port(-1, "device"),
        "Reject negative port"
    )

    check(
        not network_switch.connect_port(24, "device"),
        "Reject invalid port"
    )

    check(
        not network_switch.connect_port(1, ""),
        "Reject empty device ID"
    )

    check(
        network_switch.disconnect_port(0),
        "Disconnect server"
    )

    check(
        not network_switch.disconnect_port(0),
        "Reject disconnected port"
    )

    network_switch.set_power(false)

    check(
        not network_switch.is_operational(),
        "Switch offline"
    )

    var all_disabled := true

    for material in network_switch.led_materials:
        if material.emission_enabled:
            all_disabled = false

    check(all_disabled, "Disable switch LEDs")

    network_switch.set_power(true)

    check(
        network_switch.is_operational(),
        "Switch restored"
    )

    check(
        network_switch.get_device_information()["port_count"] == 24,
        "Switch port information"
    )

    check(
        router.get_device_information()["type"] == "wifi_router",
        "Router device information"
    )

    router.free()
    network_switch.free()

    print(
        "\nResults: %d/%d tests passed."
        % [passed, total]
    )

    call_deferred("finish_tests", 0 if passed == total else 1)


# environment_test_cleanup_v1
func finish_tests(exit_code: int) -> void:
    # The test function has returned: local references are now out of scope.
    # Let pending deletion and deferred work finish in idle and physics.
    await process_frame
    await physics_frame
    await process_frame
    await physics_frame
    await process_frame
    quit(exit_code)
