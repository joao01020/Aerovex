extends SceneTree

const ServerRack = preload(
    "res://scripts/environment/props/server_rack.gd"
)

var passed: int = 0
var total: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        print("[FAIL] ", label)


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var server := ServerRack.new()

    root.add_child(server)

    check(server.powered, "Initially powered")
    check(not server.fault, "Initially healthy")
    check(server.is_operational(), "Operational server")

    check(
        server.device_id == "server-001",
        "Default device identifier"
    )

    check(
        server.led_materials.size() == 36,
        "Generate 36 LED indicators"
    )

    check(
        server.led_materials.size()
        == server.led_colors.size(),
        "Consistent LED configuration"
    )

    check(
        server.has_node("ServerCollision"),
        "Server collision created"
    )

    server.set_power(false)

    check(not server.powered, "Power off")
    check(not server.is_operational(), "Offline server")

    var all_disabled := true

    for material in server.led_materials:
        if material.emission_enabled:
            all_disabled = false

    check(all_disabled, "Disable all LEDs")

    server.set_power(true)

    check(server.is_operational(), "Restore power")

    server.set_fault(true)

    check(server.fault, "Activate fault")
    check(not server.is_operational(), "Faulty server")

    server.animation_step = 0
    server.update_leds()

    check(
        server.led_materials[0].emission == ServerRack.ORANGE,
        "Fault indicator color"
    )

    server.set_fault(false)

    check(server.is_operational(), "Recover from fault")

    var information := server.get_device_information()

    check(
        information["id"] == server.device_id,
        "Device information identifier"
    )

    check(
        information["type"] == "server",
        "Device information type"
    )

    check(
        information["operational"],
        "Device information status"
    )

    server.free()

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
