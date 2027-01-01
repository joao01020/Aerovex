extends SceneTree

const Adapter = preload(
    "res://scripts/core/persistence/adapters/"
    + "player_world_save_adapter.gd"
)

const Fatigue = preload(
    "res://scripts/player/player_fatigue.gd"
)

const NightCycle = preload(
    "res://scripts/world/night_cycle.gd"
)

const Manager = preload(
    "res://scripts/core/persistence/save_manager.gd"
)


class TestPlayer extends CharacterBody3D:
    var head := Node3D.new()
    var fatigue := Fatigue.new()
    var last_warned_stage := 0
    var fatigue_warning_timer: Timer
    var fatigue_warning_label: Label

    func _ready() -> void:
        add_child(head)


class TestAtmosphere extends Node:
    signal daylight_changed(value: float)

    var current_hour := 23.0
    var time_paused := false
    var last_clock_tick := 0
    var update_timer := 0.0
    var visual_updates := 0

    func update_atmosphere() -> void:
        visual_updates += 1
        daylight_changed.emit(0.0)


class TestSleepService extends Node:
    var night_cycle := NightCycle.new()
    var sleeping := false
    var forced_rest := false
    var dawn_pending := false
    var fatigue_return_requested := false


var passed := 0
var failed := 0
var night_events := 0
var daylight_events := 0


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
    var player := TestPlayer.new()
    var atmosphere := TestAtmosphere.new()
    var sleep := TestSleepService.new()

    root.add_child(player)
    root.add_child(atmosphere)
    root.add_child(sleep)

    var adapter := Adapter.new(
        player, atmosphere, sleep
    )

    var manager := Manager.new()

    manager.configure_directory(
        "user://player_world_test_%d_%d" % [
            OS.get_process_id(),
            Time.get_ticks_usec()
        ]
    )

    sleep.night_cycle.night_changed.connect(
        func(_previous: int, _current: int) -> void:
            night_events += 1
    )

    atmosphere.daylight_changed.connect(
        func(_value: float) -> void:
            daylight_events += 1
    )

    check(
        adapter.dependencies_available(),
        "Dependencies available"
    )

    check(
        adapter.can_capture(),
        "Stable gameplay can be captured"
    )

    player.global_position = Vector3(13.5, 0.25, -42.0)
    player.rotation.y = 1.25
    player.head.rotation.x = -0.5

    atmosphere.current_hour = 4.5

    check(
        sleep.night_cycle.restore_night(7),
        "Restore valid night"
    )

    player.fatigue.rest_quality = 0.65
    player.fatigue.update(4.5)
    player.last_warned_stage = 3

    var expected_energy := player.fatigue.energy
    var expected_stage := player.fatigue.stage
    var expected_walk := player.fatigue.walk_multiplier
    var expected_sprint := player.fatigue.sprint_multiplier

    var snapshot := adapter.export_save_state()

    check(
        adapter.validate_save_state(snapshot),
        "Validate exported state"
    )

    check(
        manager.register_system("player_world", adapter, 10),
        "Register player world adapter"
    )

    check(
        manager.save_game(),
        "Save player and world"
    )

    player.global_position = Vector3.ZERO
    player.rotation.y = 0.0
    player.head.rotation.x = 0.0
    player.velocity = Vector3(5.0, 1.0, 0.0)

    atmosphere.current_hour = 23.0
    atmosphere.last_clock_tick = 123456
    atmosphere.update_timer = 0.5

    sleep.night_cycle.restore_night(1)

    player.fatigue.restore_rest(1.0)
    player.last_warned_stage = 0

    check(
        manager.load_game(),
        "Restore player and world"
    )

    check(
        player.global_position.is_equal_approx(
            Vector3(13.5, 0.25, -42.0)
        ),
        "Restore position"
    )

    check(
        is_equal_approx(player.rotation.y, 1.25),
        "Restore yaw"
    )

    check(
        is_equal_approx(player.head.rotation.x, -0.5),
        "Restore camera pitch"
    )

    check(
        player.velocity == Vector3.ZERO,
        "Discard transient velocity"
    )

    check(
        atmosphere.current_hour == 4.5,
        "Restore world hour"
    )

    check(
        sleep.night_cycle.get_current_night() == 7,
        "Restore exact night"
    )

    check(
        night_events == 0,
        "No night progression event"
    )

    check(
        daylight_events == 0,
        "No daylight signal during restoration"
    )

    check(
        not atmosphere.is_blocking_signals(),
        "Restore previous signal configuration"
    )

    check(
        atmosphere.last_clock_tick == 0
        and atmosphere.update_timer == 0.0,
        "Reset clock timing"
    )

    check(
        atmosphere.visual_updates == 1,
        "Refresh atmosphere once"
    )

    check(
        player.fatigue.rest_quality == 0.65,
        "Restore street rest quality"
    )

    check(
        is_equal_approx(
            player.fatigue.energy, expected_energy
        ),
        "Recalculate energy"
    )

    check(
        player.fatigue.stage == expected_stage,
        "Recalculate fatigue stage"
    )

    check(
        is_equal_approx(
            player.fatigue.walk_multiplier, expected_walk
        ),
        "Restore walking penalty"
    )

    check(
        is_equal_approx(
            player.fatigue.sprint_multiplier, expected_sprint
        ),
        "Restore sprint penalty"
    )

    check(
        player.last_warned_stage == 3,
        "Preserve fatigue warning history"
    )

    check(
        adapter.export_save_state() == snapshot,
        "Exact state roundtrip"
    )

    for invalid_state in [
        {"night": 0},
        {"night": 1.0},
        {"hour": 24.0},
        {"hour": -1.0},
        {"rest_quality": 1.5},
        {"position": [INF, 0.0, 0.0]},
        {"last_warned_stage": 99}
    ]:
        var invalid := snapshot.duplicate(true)
        invalid.merge(invalid_state, true)

        check(
            not adapter.restore_save_state(invalid),
            "Reject invalid state: " + str(invalid_state)
        )

    check(
        adapter.export_save_state() == snapshot,
        "Invalid states preserve live state"
    )

    for property_name in [
        "sleeping",
        "forced_rest",
        "dawn_pending",
        "fatigue_return_requested"
    ]:
        sleep.set(property_name, true)

        check(
            not manager.save_game(),
            "Reject save during " + property_name
        )

        check(
            not manager.load_game(),
            "Reject load during " + property_name
        )

        sleep.set(property_name, false)

    atmosphere.time_paused = true

    check(
        not manager.save_game(),
        "Reject save while clock is paused"
    )

    atmosphere.time_paused = false

    check(
        manager.has_valid_save(),
        "Rejected operations preserve disk save"
    )

    check(
        manager.load_game(),
        "Restore after stable state returns"
    )

    var storage = manager.storage

    manager.free()

    for path in [
        storage.get_primary_path(),
        storage.get_backup_path(),
        storage.get_temporary_path(),
        storage.get_backup_path() + ".tmp"
    ]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(path)

    DirAccess.remove_absolute(storage.directory)

    player.free()
    atmosphere.free()
    sleep.free()

    print("===== PLAYER WORLD PERSISTENCE =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)
