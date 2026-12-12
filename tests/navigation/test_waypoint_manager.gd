extends SceneTree

const WaypointManager = preload(
    "res://scripts/navigation/waypoint_manager.gd"
)

var checks := 0
var failures := 0


func _initialize() -> void:
    var manager := WaypointManager.new()

    check(not manager.has_destination, "Initial state")

    manager.set_destination(Vector2(100, 50))

    check(manager.has_destination, "Destination enabled")
    check(
        manager.destination == Vector2(100, 50),
        "Destination coordinates"
    )

    manager.set_route(PackedVector2Array([
        Vector2(0, 0),
        Vector2(100, 0),
        Vector2(100, 50)
    ]))

    check(
        is_equal_approx(manager.get_route_distance(), 150.0),
        "Route distance"
    )

    check(
        not manager.check_arrival(Vector2.ZERO),
        "Destination not reached"
    )

    check(
        manager.check_arrival(Vector2(99, 50)),
        "Destination reached"
    )

    check(not manager.has_destination, "Destination cleared")
    check(manager.route.is_empty(), "Route cleared")

    manager.set_destination(Vector2(INF, 0))

    check(
        not manager.has_destination,
        "Invalid coordinates rejected"
    )

    manager.set_destination(Vector2(10, 20))
    manager.clear_destination()

    check(not manager.has_destination, "Manual cancellation")

    print(
        "[WaypointManager] ",
        checks - failures,
        "/",
        checks,
        " checks passed"
    )

    quit(1 if failures > 0 else 0)


func check(condition: bool, description: String) -> void:
    checks += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        print("[FAIL] ", description)
