extends SceneTree

const ModularCeiling = preload(
    "res://scripts/environment/props/modular_ceiling.gd"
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
    var ceiling := ModularCeiling.new()

    ceiling.width = 12.0
    ceiling.depth = 10.0
    ceiling.active_light_limit = 4

    root.add_child(ceiling)

    check(
        ceiling.get_fixture_count() == 12,
        "Generate twelve fixtures"
    )

    check(
        ceiling.get_active_light_count() == 4,
        "Limit real light sources"
    )

    var powered_count: int = 0

    for fixture in ceiling.fixtures:
        if fixture.powered:
            powered_count += 1

    check(
        powered_count == 6,
        "Initial night lighting pattern"
    )

    ceiling.set_power(false)

    check(
        ceiling.get_active_light_count() == 0,
        "Disable real lights"
    )

    var all_disabled := true

    for fixture in ceiling.fixtures:
        if fixture.powered:
            all_disabled = false

        if fixture.diffuser_material.emission_enabled:
            all_disabled = false

    check(
        all_disabled,
        "Disable all emissive fixtures"
    )

    ceiling.set_power(true)

    check(
        ceiling.get_active_light_count() == 4,
        "Restore real lights"
    )

    var all_enabled := true

    for fixture in ceiling.fixtures:
        if not fixture.powered:
            all_enabled = false

    check(
        all_enabled,
        "Enable all fixtures"
    )

    ceiling.restore_night_pattern()

    powered_count = 0

    for fixture in ceiling.fixtures:
        if fixture.powered:
            powered_count += 1

    check(
        powered_count == 6,
        "Restore night pattern"
    )

    check(
        ceiling.get_active_light_count() <= 4,
        "Preserve light source budget"
    )

    ceiling.free()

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
