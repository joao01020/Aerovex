extends SceneTree

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

const SurveillanceService = preload(
    "res://scripts/surveillance/surveillance_service.gd"
)

var passed: int = 0
var total: int = 0

var detection_events: int = 0
var detected_by: String = ""


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func on_drone_detected(camera_id: String) -> void:
    detection_events += 1
    detected_by = camera_id


func create_camera(
    camera_id: String,
    model: SecurityCamera.CameraType
) -> SecurityCamera:
    var camera := SecurityCamera.new()

    camera.device_id = camera_id
    camera.camera_type = model
    camera.automatic_scan = false
    camera.position = Vector3(0, 3, 0)

    root.add_child(camera)

    return camera


func run_tests() -> void:
    var service := SurveillanceService.new()

    root.add_child(service)

    service.drone_detected.connect(on_drone_detected)

    check(
        not service.is_enabled(),
        "Surveillance disabled by default"
    )

    check(
        service.get_camera_count() == 0,
        "Initially empty camera registry"
    )

    var first := create_camera(
        "camera-001",
        SecurityCamera.CameraType.BULLET
    )

    var second := create_camera(
        "camera-002",
        SecurityCamera.CameraType.DOME
    )

    check(
        service.register_camera(first, 5.0),
        "Register bullet camera"
    )

    check(
        service.register_camera(second, 8.0),
        "Register dome camera"
    )

    check(
        service.get_camera_count() == 2,
        "Two registered cameras"
    )

    check(
        not service.register_camera(first, 5.0),
        "Duplicate camera rejected"
    )

    check(
        not service.register_camera(null, 5.0),
        "Null camera rejected"
    )

    var third := create_camera(
        "camera-003",
        SecurityCamera.CameraType.BULLET
    )

    check(
        not service.register_camera(third, -1.0),
        "Negative altitude rejected"
    )

    check(
        not service.register_camera(third, INF),
        "Infinite altitude rejected"
    )

    third.device_id = "camera-001"

    check(
        not service.register_camera(third, 5.0),
        "Duplicate identifier rejected"
    )

    third.free()

    var target := Vector3(0, 4, -10)

    service.update_surveillance(target, 3.0)

    check(
        not service.is_drone_detected(),
        "Disabled surveillance cannot detect"
    )

    service.set_enabled(true)

    check(
        service.is_enabled(),
        "Surveillance enabled"
    )

    service.update_surveillance(target, 0.5)

    check(
        is_equal_approx(
            service.get_exposure_ratio("camera-001"),
            1.0 / 3.0
        ),
        "Bullet camera tracks exposure"
    )

    check(
        is_equal_approx(
            service.get_exposure_ratio("camera-002"),
            1.0 / 3.0
        ),
        "Dome camera tracks exposure"
    )

    check(
        not service.is_drone_detected(),
        "No premature detection"
    )

    target.y = 6.0

    service.update_surveillance(target, 0.5)

    check(
        service.get_exposure_ratio("camera-001") == 0.0,
        "Escape lower altitude camera"
    )

    check(
        is_equal_approx(
            service.get_exposure_ratio("camera-002"),
            2.0 / 3.0
        ),
        "Higher altitude camera continues tracking"
    )

    check(
        is_equal_approx(
            service.get_max_exposure_ratio(),
            2.0 / 3.0
        ),
        "Maximum exposure ratio"
    )

    service.update_surveillance(target, 0.5)

    check(
        service.is_drone_detected(),
        "Detection confirmed by service"
    )

    check(
        detection_events == 1,
        "Single detection event"
    )

    check(
        detected_by == "camera-002",
        "Correct detecting camera"
    )

    target.y = 20.0

    service.update_surveillance(target, 10.0)

    check(
        service.is_drone_detected(),
        "Detection persists after escape"
    )

    check(
        detection_events == 1,
        "Duplicate detection suppressed"
    )

    service.reset_exposure()

    check(
        not service.is_drone_detected(),
        "Explicit reset clears detection"
    )

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Explicit reset clears all counters"
    )

    target.y = 4.0

    first.set_power(false)

    service.update_surveillance(target, 0.5)

    check(
        service.get_exposure_ratio("camera-001") == 0.0,
        "Powered-off camera cannot detect"
    )

    check(
        service.get_exposure_ratio("camera-002") > 0.0,
        "Other camera remains operational"
    )

    first.set_power(true)

    service.update_surveillance(target, 0.25)

    check(
        service.get_exposure_ratio("camera-001") > 0.0,
        "Restored camera tracks exposure"
    )

    service.update_surveillance(target, 1.0, false)

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Unavailable target clears exposure"
    )

    service.update_surveillance(target, 0.5)

    service.set_enabled(false)

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Disabling surveillance clears exposure"
    )

    var information := service.get_camera_information(
        "camera-001"
    )

    check(
        information["max_altitude"] == 5.0,
        "Individual altitude information"
    )

    check(
        information["field_of_view"] == 70.0,
        "Horizontal surveillance field of view"
    )

    check(
        information["position"].is_equal_approx(
            first.optical_origin.global_position
        ),
        "Real optical origin"
    )

    check(
        information["direction"].is_equal_approx(
            first.get_view_direction()
        ),
        "Real optical direction"
    )

    check(
        service.get_camera_information("unknown").is_empty(),
        "Unknown camera information rejected"
    )

    check(
        service.unregister_camera("camera-001"),
        "Remove registered camera"
    )

    check(
        not service.unregister_camera("camera-001"),
        "Repeated removal rejected"
    )

    check(
        service.get_camera_count() == 1,
        "Camera registry updated"
    )

    second.free()

    service.update_surveillance(target, 0.1)

    check(
        service.get_camera_count() == 0,
        "Freed camera removed automatically"
    )

    first.free()
    service.free()

    test_multiple_targets()

    print("")
    print("===== SURVEILLANCE SERVICE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", total - passed)
    print("Total: ", total)

    quit(0 if passed == total else 1)


func test_multiple_targets() -> void:
    var service := SurveillanceService.new()
    root.add_child(service)

    var camera := create_camera(
        "camera-multiple",
        SecurityCamera.CameraType.BULLET
    )

    check(
        service.register_camera(camera, 8.0),
        "Register multiple target camera"
    )

    service.set_enabled(true)

    var events: Array[String] = []

    service.drone_detected.connect(
        func(_camera_id: String) -> void:
            events.append("drone")
    )

    service.player_detected.connect(
        func(_camera_id: String) -> void:
            events.append("player")
    )

    var target := Vector3(0, 1, -10)
    var outside := Vector3(0, 1, 10)

    check(
        SurveillanceService.DRONE_DETECTION_TIME == 1.5,
        "Drone detection duration"
    )

    check(
        SurveillanceService.PLAYER_DETECTION_TIME == 3.0,
        "Player detection duration"
    )

    service.update_targets(
        target, true, outside, false, 1.0
    )

    check(
        events.is_empty(),
        "Drone not detected before threshold"
    )

    service.update_targets(
        target, true, outside, false, 0.5
    )

    check(
        events == ["drone"],
        "Drone detected after 1.5 seconds"
    )

    service.reset_exposure()
    events.clear()

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Drone exposure reset"
    )

    service.update_targets(
        outside, false, target, true, 1.5
    )

    check(
        events.is_empty(),
        "Player not detected after 1.5 seconds"
    )

    check(
        is_equal_approx(
            service.get_max_exposure_ratio(), 0.5
        ),
        "Player exposure reaches 50 percent"
    )

    service.update_targets(
        outside, false, target, true, 1.5
    )

    check(
        events == ["player"],
        "Player detected after 3 seconds"
    )

    service.reset_exposure()
    events.clear()

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Player exposure reset"
    )

    service.update_targets(
        target, true, outside, false, 1.0
    )

    service.update_targets(
        outside, false, target, true, 1.0
    )

    check(
        events.is_empty(),
        "Target exposure counters remain independent"
    )

    check(
        is_equal_approx(
            service.get_max_exposure_ratio(),
            1.0 / 3.0
        ),
        "Unavailable drone clears only drone exposure"
    )

    service.update_targets(
        outside, false, target, true, 2.0
    )

    check(
        events == ["player"],
        "Player detection continues without drone"
    )

    service.reset_exposure()
    events.clear()

    service.update_targets(
        outside, false, target, true, 2.0
    )

    service.update_targets(
        outside, false, outside, true, 0.1
    )

    check(
        service.get_max_exposure_ratio() == 0.0,
        "Player escape clears exposure"
    )

    service.update_targets(
        outside, false, target, true, 1.0
    )

    check(
        events.is_empty(),
        "Player exposure restarts after escape"
    )

    service.reset_exposure()

    service.update_targets(
        target, true, target, true, 1.5
    )

    check(
        events == ["drone"],
        "Drone detected first during simultaneous exposure"
    )

    service.reset_exposure()
    events.clear()

    service.update_targets(
        outside, false, target, true, 3.0
    )

    check(
        events == ["player"],
        "New detection allowed after reset"
    )

    service.free()
    camera.free()
