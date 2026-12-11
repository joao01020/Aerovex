extends SceneTree

const Detection = preload(
    "res://scripts/surveillance/detection_state.gd"
)

var passed: int = 0
var total: int = 0

var detection_events: int = 0
var exposure_events: int = 0
var last_ratio: float = 0.0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func on_detection_confirmed() -> void:
    detection_events += 1


func on_exposure_changed(ratio: float) -> void:
    exposure_events += 1
    last_ratio = ratio


func _initialize() -> void:
    var state := Detection.new()

    state.detection_confirmed.connect(
        on_detection_confirmed
    )

    state.exposure_changed.connect(
        on_exposure_changed
    )

    check(
        state.get_state() == Detection.State.SAFE,
        "Initial safe state"
    )

    check(
        state.get_detection_time() == 3.0,
        "Default detection duration"
    )

    check(
        state.get_exposure_time() == 0.0,
        "Initial exposure time"
    )

    check(
        state.get_exposure_ratio() == 0.0,
        "Initial exposure ratio"
    )

    check(
        not state.is_detected(),
        "Initially undetected"
    )

    check(
        not state.is_exposed(),
        "Initially unexposed"
    )

    state.update(false, 10.0)

    check(
        state.get_state() == Detection.State.SAFE,
        "Invisible target remains safe"
    )

    check(
        exposure_events == 0,
        "No redundant safe-state event"
    )

    state.update(true, 0.0)

    check(
        state.get_state() == Detection.State.SAFE,
        "Zero delta preserves safe state"
    )

    state.update(true, 1.0)

    check(
        state.is_exposed(),
        "Exposure begins"
    )

    check(
        state.get_exposure_time() == 1.0,
        "One second of exposure"
    )

    check(
        is_equal_approx(
            state.get_exposure_ratio(), 1.0 / 3.0
        ),
        "One-third exposure ratio"
    )

    check(
        exposure_events == 1,
        "Exposure change event"
    )

    check(
        is_equal_approx(last_ratio, 1.0 / 3.0),
        "Correct event ratio"
    )

    state.update(true, 1.0)

    check(
        state.get_exposure_time() == 2.0,
        "Two seconds of exposure"
    )

    check(
        not state.is_detected(),
        "No premature detection"
    )

    state.update(false, 0.1)

    check(
        state.get_state() == Detection.State.SAFE,
        "Escape restores safe state"
    )

    check(
        state.get_exposure_time() == 0.0,
        "Escape clears accumulated exposure"
    )

    check(
        last_ratio == 0.0,
        "Escape emits zero exposure"
    )

    state.update(true, 2.9)

    check(
        not state.is_detected(),
        "Exposure below threshold"
    )

    check(
        detection_events == 0,
        "No premature detection event"
    )

    state.update(true, 0.1)

    check(
        state.is_detected(),
        "Detection confirmed at threshold"
    )

    check(
        state.get_exposure_ratio() == 1.0,
        "Full exposure ratio"
    )

    check(
        detection_events == 1,
        "Single detection event"
    )

    check(
        not state.is_exposed(),
        "Confirmed state distinct from exposure"
    )

    state.update(true, 10.0)

    check(
        state.get_exposure_time() == 3.0,
        "Exposure clamped after detection"
    )

    check(
        detection_events == 1,
        "No duplicate detection event"
    )

    state.update(false, 10.0)

    check(
        state.is_detected(),
        "Detection persists after escape"
    )

    state.reset()

    check(
        state.get_state() == Detection.State.SAFE,
        "Explicit reset restores safe state"
    )

    check(
        state.get_exposure_ratio() == 0.0,
        "Explicit reset clears exposure"
    )

    var previous_events := exposure_events

    state.reset()

    check(
        exposure_events == previous_events,
        "Repeated reset is idempotent"
    )

    state.update(true, -1.0)
    state.update(true, INF)
    state.update(true, NAN)

    check(
        state.get_state() == Detection.State.SAFE,
        "Invalid delta rejected"
    )

    check(
        state.get_exposure_time() == 0.0,
        "Invalid delta preserves exposure time"
    )

    for frame in range(180):
        state.update(true, 1.0 / 60.0)

    check(
        state.is_detected(),
        "Detection at simulated 60 FPS"
    )

    check(
        detection_events == 2,
        "Detection available after explicit reset"
    )

    var first := Detection.new()
    var second := Detection.new()

    first.update(true, 2.0)

    check(
        second.get_exposure_time() == 0.0,
        "Independent camera counters"
    )

    second.update(true, 1.0)
    first.update(false, 0.1)

    check(
        second.get_exposure_time() == 1.0,
        "One camera reset preserves another"
    )

    var custom := Detection.new(5.0)

    check(
        custom.get_detection_time() == 5.0,
        "Custom detection duration"
    )

    custom.update(true, 3.0)

    check(
        not custom.is_detected(),
        "Custom threshold respected"
    )

    custom.update(true, 2.0)

    check(
        custom.is_detected(),
        "Custom detection confirmed"
    )

    for duration in [0.0, -1.0, INF, NAN]:
        var invalid := Detection.new(duration)

        check(
            invalid.get_detection_time() == 3.0,
            "Invalid duration fallback: " + str(duration)
        )

    var overflow := Detection.new()

    overflow.update(true, 100.0)

    check(
        overflow.is_detected(),
        "Large delta confirms detection"
    )

    check(
        overflow.get_exposure_time() == 3.0,
        "Large delta clamped"
    )

    print("")
    print("===== DETECTION STATE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", total - passed)
    print("Total: ", total)

    quit(0 if passed == total else 1)
