extends SceneTree

const Detector = preload(
    "res://scripts/surveillance/camera_detector.gd"
)

const ORIGIN := Vector3(0.0, 3.0, 0.0)
const DIRECTION := Vector3(0.0, 0.0, -1.0)

var passed: int = 0
var total: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func inside(target: Vector3) -> bool:
    return Detector.is_inside_detection_area(
        ORIGIN, DIRECTION, target
    )


func target_at(
    angle: float,
    distance: float,
    altitude: float
) -> Vector3:
    var radians := deg_to_rad(angle)

    return Vector3(
        sin(radians) * distance,
        altitude,
        -cos(radians) * distance
    )


func _initialize() -> void:
    check(
        Detector.DEFAULT_RANGE == 18.0,
        "Default detection range"
    )

    check(
        Detector.DEFAULT_FIELD_OF_VIEW == 70.0,
        "Default field of view"
    )

    check(
        Detector.get_altitude(Vector3(0, 8, 0)) == 8.0,
        "Global altitude"
    )

    check(
        Detector.get_altitude(Vector3(0, -2, 0)) == 0.0,
        "Negative altitude clamped"
    )

    check(
        is_equal_approx(
            Detector.get_horizontal_distance(
                ORIGIN, Vector3(3, 100, 4)
            ),
            5.0
        ),
        "Horizontal distance ignores altitude"
    )

    check(
        inside(Vector3(0, 4, -10)),
        "Target directly ahead"
    )

    check(
        not inside(Vector3(0, 4, 10)),
        "Target behind camera"
    )

    check(
        not inside(Vector3(10, 4, 0)),
        "Target beside camera"
    )

    check(
        inside(Vector3(0, 4, -18)),
        "Inclusive range boundary"
    )

    check(
        not inside(Vector3(0, 4, -18.01)),
        "Target beyond range"
    )

    check(
        inside(target_at(34.0, 10.0, 4.0)),
        "Inside right field of view"
    )

    check(
        inside(target_at(-34.0, 10.0, 4.0)),
        "Inside left field of view"
    )

    check(
        inside(target_at(35.0, 10.0, 4.0)),
        "Inclusive right angular boundary"
    )

    check(
        inside(target_at(-35.0, 10.0, 4.0)),
        "Inclusive left angular boundary"
    )

    check(
        not inside(target_at(36.0, 10.0, 4.0)),
        "Outside right field of view"
    )

    check(
        not inside(target_at(-36.0, 10.0, 4.0)),
        "Outside left field of view"
    )

    check(
        inside(Vector3(0, 8, -10)),
        "Inclusive altitude boundary"
    )

    check(
        not inside(Vector3(0, 8.01, -10)),
        "Safe altitude"
    )

    check(
        Detector.is_altitude_safe(
            Vector3(0, 9, -10), 8.0
        ),
        "Altitude safety query"
    )

    check(
        not Detector.is_altitude_safe(
            Vector3(0, 8, -10), 8.0
        ),
        "Boundary altitude remains exposed"
    )

    for limit in [5.0, 8.0, 12.0, 15.0]:
        check(
            Detector.is_inside_detection_area(
                ORIGIN,
                DIRECTION,
                Vector3(0, limit, -10),
                18.0, 70.0, limit
            ),
            "Individual altitude boundary: " + str(limit)
        )

        check(
            not Detector.is_inside_detection_area(
                ORIGIN,
                DIRECTION,
                Vector3(0, limit + 0.1, -10),
                18.0, 70.0, limit
            ),
            "Individual safe altitude: " + str(limit)
        )

    check(
        not inside(ORIGIN),
        "Coincident target rejected"
    )

    check(
        not inside(Vector3(0, 6, 0)),
        "Zero horizontal distance rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN, Vector3.ZERO, Vector3(0, 4, -10)
        ),
        "Zero direction rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN, Vector3.UP, Vector3(0, 4, -10)
        ),
        "Vertical-only direction rejected"
    )

    check(
        Detector.is_inside_detection_area(
            ORIGIN,
            Vector3(0, -2, -1),
            Vector3(0, 4, -10)
        ),
        "Camera pitch ignored by horizontal detection"
    )

    check(
        Detector.is_inside_detection_area(
            ORIGIN,
            Vector3(1, 0, 0),
            Vector3(10, 4, 0)
        ),
        "Rotated camera direction"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            0.0
        ),
        "Zero range rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            -18.0
        ),
        "Negative range rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            INF
        ),
        "Infinite range rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            18.0, 0.0
        ),
        "Zero field of view rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            18.0, 180.0
        ),
        "Invalid field of view rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            18.0, NAN
        ),
        "Non-finite field of view rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            18.0, 70.0, -1.0
        ),
        "Negative altitude limit rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            DIRECTION,
            Vector3(0, 4, -10),
            18.0, 70.0, INF
        ),
        "Infinite altitude limit rejected"
    )

    check(
        not inside(Vector3(NAN, 4, -10)),
        "Invalid target rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            Vector3(INF, 0, 0),
            DIRECTION,
            Vector3(0, 4, -10)
        ),
        "Invalid origin rejected"
    )

    check(
        not Detector.is_inside_detection_area(
            ORIGIN,
            Vector3(NAN, 0, -1),
            Vector3(0, 4, -10)
        ),
        "Invalid direction rejected"
    )

    print("")
    print("===== CAMERA DETECTOR TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", total - passed)
    print("Total: ", total)

    quit(0 if passed == total else 1)
