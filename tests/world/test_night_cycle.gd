extends SceneTree

const NightCycle = preload(
    "res://scripts/world/night_cycle.gd"
)

var passed: int = 0
var failed: int = 0

var events: Array[Vector2i] = []


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var cycle := NightCycle.new()

    cycle.night_changed.connect(
        func(previous: int, current: int) -> void:
            events.append(Vector2i(previous, current))
    )

    check(
        cycle.get_current_night() == 1,
        "Initial night"
    )

    check(
        cycle.get_wake_hour() == 23.0,
        "Default wake hour"
    )

    check(
        cycle.get_night_identifier() == "01",
        "Initial night identifier"
    )

    check(
        cycle.get_information()["elapsed_nights"] == 0,
        "Initially no elapsed nights"
    )

    check(
        events.is_empty(),
        "No initial transition event"
    )

    check(
        cycle.advance_night() == 2,
        "First night advancement"
    )

    check(
        cycle.get_current_night() == 2,
        "Current night updated"
    )

    check(
        cycle.get_night_identifier() == "02",
        "Second night identifier"
    )

    check(
        events.size() == 1,
        "Transition event emitted"
    )

    check(
        events == [Vector2i(1, 2)],
        "Correct transition values"
    )

    check(
        cycle.advance_night() == 3,
        "Second night advancement"
    )

    check(
        events == [Vector2i(1, 2), Vector2i(2, 3)],
        "Sequential transition events"
    )

    check(
        cycle.get_information()["elapsed_nights"] == 2,
        "Elapsed nights updated"
    )

    check(
        cycle.get_information()["current_night"] == 3,
        "Current night information"
    )

    check(
        cycle.get_information()["wake_hour"] == 23.0,
        "Wake hour preserved"
    )

    for index in range(7):
        cycle.advance_night()

    check(
        cycle.get_current_night() == 10,
        "Multiple night advancements"
    )

    check(
        cycle.get_night_identifier() == "10",
        "Double-digit night identifier"
    )

    check(
        events.size() == 9,
        "All transition events preserved"
    )

    var independent_cycle := NightCycle.new()

    check(
        independent_cycle.get_current_night() == 1,
        "Independent cycle initialization"
    )

    check(
        cycle.get_current_night() == 10,
        "Existing cycle preserved"
    )

    var information := cycle.get_information()
    information["current_night"] = 999

    check(
        cycle.get_current_night() == 10,
        "Information copy protects internal state"
    )

    print("")
    print("===== NIGHT CYCLE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
