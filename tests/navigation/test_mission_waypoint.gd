extends SceneTree

const MissionWaypoint = preload(
    "res://scripts/navigation/mission_waypoint.gd"
)

var passed: int = 0
var total: int = 0


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        printerr("[FAIL] ", label)


func _initialize() -> void:
    var waypoint := MissionWaypoint.new(
        "test_target",
        "Test target",
        Vector3(30, 20, 40)
    )

    check(
        waypoint.is_valid(),
        "Valid waypoint"
    )

    check(
        waypoint.active,
        "Initially active waypoint"
    )

    check(
        waypoint.waypoint_id == "test_target",
        "Waypoint identifier"
    )

    check(
        waypoint.waypoint_type
        == MissionWaypoint.Type.MISSION_TARGET,
        "Default waypoint type"
    )

    check(
        waypoint.arrival_radius == 5.0,
        "Default arrival radius"
    )

    check(
        waypoint.get_map_position()
        == Vector2(30, 40),
        "Map position conversion"
    )

    check(
        waypoint.get_horizontal_distance(
            Vector3.ZERO
        ) == 50.0,
        "Horizontal distance"
    )

    check(
        is_equal_approx(
            waypoint.get_spatial_distance(
                Vector3.ZERO
            ),
            sqrt(2900.0)
        ),
        "Spatial distance"
    )

    check(
        not waypoint.has_arrived(Vector3.ZERO),
        "Outside arrival radius"
    )

    check(
        waypoint.has_arrived(
            Vector3(30, 0, 40)
        ),
        "Horizontal arrival"
    )

    check(
        not waypoint.has_arrived(
            Vector3(30, 0, 40),
            true
        ),
        "Reject incorrect flight altitude"
    )

    check(
        waypoint.has_arrived(
            Vector3(30, 20, 40),
            true
        ),
        "Spatial arrival"
    )

    check(
        waypoint.has_arrived(
            Vector3(35, 20, 40)
        ),
        "Arrival radius boundary"
    )

    check(
        not waypoint.has_arrived(
            Vector3(36, 20, 40)
        ),
        "Outside radius boundary"
    )

    waypoint.set_active(false)

    check(
        not waypoint.active,
        "Deactivate waypoint"
    )

    check(
        not waypoint.has_arrived(
            waypoint.position
        ),
        "Inactive waypoint cannot be reached"
    )

    waypoint.set_active(true)

    check(
        waypoint.active,
        "Reactivate waypoint"
    )

    check(
        waypoint.update_position(
            Vector3(10, 5, 15)
        ),
        "Update waypoint position"
    )

    check(
        waypoint.get_map_position()
        == Vector2(10, 15),
        "Updated map position"
    )

    check(
        not waypoint.update_position(
            waypoint.position
        ),
        "Ignore unchanged position"
    )

    check(
        not waypoint.update_position(
            Vector3(INF, 0, 0)
        ),
        "Reject invalid position"
    )

    check(
        not waypoint.has_arrived(
            Vector3(NAN, 0, 0)
        ),
        "Reject invalid origin"
    )

    var information := waypoint.get_information()

    check(
        information["id"] == "test_target",
        "Waypoint information identifier"
    )

    check(
        information["position"]
        == Vector3(10, 5, 15),
        "Waypoint information position"
    )

    var return_point := MissionWaypoint.new(
        "residence",
        "Residence",
        Vector3.ZERO,
        MissionWaypoint.Type.RETURN_POINT,
        3.0
    )

    check(
        return_point.waypoint_type
        == MissionWaypoint.Type.RETURN_POINT,
        "Return waypoint type"
    )

    check(
        return_point.arrival_radius == 3.0,
        "Custom arrival radius"
    )

    var invalid := MissionWaypoint.new(
        "",
        "Invalid",
        Vector3.ZERO
    )

    check(
        not invalid.is_valid(),
        "Reject empty identifier"
    )

    var invalid_position := MissionWaypoint.new(
        "invalid",
        "Invalid",
        Vector3(INF, 0, 0)
    )

    check(
        not invalid_position.is_valid(),
        "Reject non-finite position"
    )

    var minimum_radius := MissionWaypoint.new(
        "minimum",
        "Minimum",
        Vector3.ZERO,
        MissionWaypoint.Type.CUSTOM,
        -10.0
    )

    check(
        minimum_radius.arrival_radius == 0.1,
        "Clamp negative radius"
    )

    var invalid_radius := MissionWaypoint.new(
        "radius",
        "Radius",
        Vector3.ZERO,
        MissionWaypoint.Type.CUSTOM,
        NAN
    )

    check(
        invalid_radius.arrival_radius == 5.0,
        "Handle non-finite radius"
    )

    print("")
    print(
        "Results: %d/%d tests passed." %
        [passed, total]
    )

    quit(0 if passed == total else 1)
