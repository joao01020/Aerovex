extends SceneTree

const OfficeDecoration = preload(
    "res://scripts/environment/props/office_decoration.gd"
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
    var expected_types: Array[String] = [
        "plant",
        "waste_bin",
        "wall_clock",
        "wall_art",
        "fire_extinguisher",
        "water_dispenser"
    ]

    for index in range(expected_types.size()):
        var decoration := OfficeDecoration.new()

        decoration.decoration_type = (
            index as OfficeDecoration.DecorationType
        )

        root.add_child(decoration)

        var label := expected_types[index]

        check(
            decoration.get_decoration_type() == label,
            label + ": correct type"
        )

        check(
            decoration.get_child_count() > 5,
            label + ": geometry generated"
        )

        check(
            not decoration.materials.is_empty(),
            label + ": materials generated"
        )

        var expects_collision := index not in [2, 3]

        check(
            decoration.has_node("DecorationCollision")
                == expects_collision,
            label + ": collision configuration"
        )

        if index == 2:
            check(
                is_instance_valid(decoration.hour_hand),
                "Clock hour hand"
            )

            check(
                is_instance_valid(decoration.minute_hand),
                "Clock minute hand"
            )

            check(
                is_instance_valid(decoration.second_hand),
                "Clock second hand"
            )

            decoration.set_clock_time(3, 30, 15)

            check(
                is_equal_approx(
                    decoration.hour_hand.rotation_degrees.z,
                    105.0
                ),
                "Clock hour rotation"
            )

            check(
                is_equal_approx(
                    decoration.minute_hand.rotation_degrees.z,
                    180.0
                ),
                "Clock minute rotation"
            )

            check(
                is_equal_approx(
                    decoration.second_hand.rotation_degrees.z,
                    90.0
                ),
                "Clock second rotation"
            )

        decoration.free()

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
