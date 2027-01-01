extends SceneTree

const Fatigue = preload(
    "res://scripts/player/player_fatigue.gd"
)

var passed := 0
var failed := 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, message: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", message)
    else:
        failed += 1
        print("[FAIL] ", message)


func run_tests() -> void:
    var fatigue := Fatigue.new()

    fatigue.update(23.0)

    check(
        is_equal_approx(fatigue.energy, 100.0),
        "Full energy at wake hour"
    )

    check(
        fatigue.stage == Fatigue.Stage.RESTED,
        "Rested at 23:00"
    )

    fatigue.update(0.0)

    check(
        is_equal_approx(fatigue.elapsed_hours, 1.0),
        "Midnight transition"
    )

    fatigue.update(3.49)

    check(
        fatigue.stage == Fatigue.Stage.RESTED,
        "No early fatigue"
    )

    fatigue.update(3.5)

    check(
        fatigue.stage == Fatigue.Stage.DROWSY,
        "Drowsy at 03:30"
    )

    check(
        is_equal_approx(fatigue.sprint_multiplier, 1.0),
        "No early movement penalty"
    )

    fatigue.update(4.5)

    check(
        fatigue.stage == Fatigue.Stage.TIRED,
        "Tired at 04:30"
    )

    check(
        is_equal_approx(fatigue.sprint_multiplier, 0.9),
        "Reduced sprint speed"
    )

    fatigue.update(5.0)

    check(
        fatigue.stage == Fatigue.Stage.VERY_TIRED,
        "Very tired at 05:00"
    )

    fatigue.update(5.5)

    check(
        fatigue.stage == Fatigue.Stage.EXHAUSTED,
        "Exhausted at 05:30"
    )

    fatigue.update(5.75)

    check(
        fatigue.stage == Fatigue.Stage.CRITICAL,
        "Critical fatigue at 05:45"
    )

    check(
        is_equal_approx(fatigue.walk_multiplier, 0.8),
        "Critical walking penalty"
    )

    check(
        is_equal_approx(fatigue.sprint_multiplier, 0.6),
        "Critical sprint penalty"
    )

    check(
        not fatigue.needs_sleep(),
        "Sleep limit not reached before 06:00"
    )

    fatigue.update(6.0)

    check(
        fatigue.needs_sleep(),
        "Sleep limit at 06:00"
    )

    check(
        is_zero_approx(fatigue.energy),
        "Energy depleted at sleep limit"
    )

    fatigue.update(12.0)

    check(
        fatigue.needs_sleep(),
        "Daytime remains exhausted"
    )

    fatigue.restore_rest(0.65)

    check(
        is_equal_approx(fatigue.energy, 65.0),
        "Partial rest quality"
    )

    check(
        fatigue.walk_multiplier < 1.0,
        "Poor rest affects walking"
    )

    check(
        fatigue.sprint_multiplier < 1.0,
        "Poor rest affects sprinting"
    )

    fatigue.restore_rest()

    check(
        is_equal_approx(fatigue.energy, 100.0),
        "Full rest recovery"
    )

    check(
        is_equal_approx(fatigue.walk_multiplier, 1.0),
        "Walking speed restored"
    )

    check(
        is_equal_approx(fatigue.sprint_multiplier, 1.0),
        "Sprint speed restored"
    )

    print("")
    print("===== PLAYER FATIGUE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
