extends SceneTree

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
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
    for index in range(2):
        var device := SecurityCamera.new()

        device.camera_type = (
            index as SecurityCamera.CameraType
        )

        device.device_id = "camera-%03d" % (index + 1)

        device.automatic_scan = false

        root.add_child(device)

        var model := "bullet" if index == 0 else "dome"

        check(
            device.is_operational(),
            model + ": operational"
        )

        check(
            is_instance_valid(device.camera_head),
            model + ": camera head generated"
        )

        check(
            is_instance_valid(device.optical_origin),
            model + ": optical origin generated"
        )

        check(
            is_instance_valid(device.led_material),
            model + ": indicator generated"
        )

        var origin := device.optical_origin.global_position
        var direction := device.get_view_direction()

        check(
            is_equal_approx(direction.length(), 1.0),
            model + ": normalized view direction"
        )

        check(
            device.is_position_in_view(
                origin + direction * 5.0
            ),
            model + ": target in view"
        )

        check(
            not device.is_position_in_view(
                origin - direction * 5.0
            ),
            model + ": target behind camera"
        )

        check(
            not device.is_position_in_view(
                origin + direction * 30.0
            ),
            model + ": target outside range"
        )

        var side := (
            device.optical_origin.global_transform.basis.x
        ).normalized()

        check(
            not device.is_position_in_view(
                origin + side * 5.0
            ),
            model + ": target outside field of view"
        )

        check(
            not device.is_position_in_view(origin),
            model + ": reject zero distance"
        )

        check(
            not device.is_position_in_view(
                Vector3(INF, 0, 0)
            ),
            model + ": reject invalid position"
        )

        device.set_power(false)

        check(
            not device.is_operational(),
            model + ": power off"
        )

        check(
            not device.led_material.emission_enabled,
            model + ": indicator disabled"
        )

        check(
            not device.is_position_in_view(
                origin + direction * 5.0
            ),
            model + ": offline detection disabled"
        )

        device.set_power(true)

        check(
            device.is_operational(),
            model + ": restore power"
        )

        var information := device.get_device_information()

        check(
            information["model"] == model,
            model + ": device model"
        )

        check(
            information["type"] == "security_camera",
            model + ": device type"
        )

        check(
            information["id"] == device.device_id,
            model + ": device identifier"
        )

        device.free()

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
