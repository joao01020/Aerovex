extends SceneTree

const MAX_GRADE := 0.08
const MIN_RADIUS := 50.0

var failures := 0
var checks := 0


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    var scene := load("res://scenes/world/main.tscn") as PackedScene
    var world := scene.instantiate()
    root.add_child(world)
    current_scene = world

    await process_frame

    var terrain := world.find_child("Terrain", true, false)

    if terrain == null:
        print("[FAIL] Terrain unavailable")
        world.queue_free()
        call_deferred("finish_tests", 1)
        return

    for index in [0, 1, 3]:
        var profile = terrain.call("get_road_profile", index)

        inspect_road(
            "CurvedRoad_%d" % index,
            profile.points
        )

    var overpass = terrain.call("get_overpass_profile")

    inspect_road(
        "RailwayOverpassRoad",
        overpass.points
    )

    print("[RoadGeometry] Checks: ", checks)
    print("[RoadGeometry] Failures: ", failures)

    world.queue_free()
    call_deferred("finish_tests", 1 if failures > 0 else 0)


func inspect_road(
    road_name: String,
    points: Array[Vector3]
) -> void:
    check(points.size() >= 9, "Centerline samples")

    if points.size() < 9:
        return

    var max_grade := 0.0
    var min_radius := INF
    var max_grade_position := Vector3.ZERO
    var min_radius_position := Vector3.ZERO

    for i in range(1, points.size()):
        var delta := points[i] - points[i - 1]
        var horizontal := Vector2(delta.x, delta.z).length()

        if horizontal < 0.001:
            continue

        var grade := absf(delta.y) / horizontal

        if grade > max_grade:
            max_grade = grade
            max_grade_position = points[i]

    # Use a wider sampling window to reduce numerical noise.
    for i in range(4, points.size() - 4):
        var a := Vector2(
            points[i - 4].x, points[i - 4].z
        )
        var b := Vector2(points[i].x, points[i].z)
        var c := Vector2(
            points[i + 4].x, points[i + 4].z
        )

        var area := absf((b - a).cross(c - a)) * 0.5

        if area < 0.0001:
            continue

        var radius := (
            a.distance_to(b)
            * b.distance_to(c)
            * c.distance_to(a)
        ) / (4.0 * area)

        if radius < min_radius:
            min_radius = radius
            min_radius_position = points[i]

    print("\n[RoadGeometry] ", road_name)
    print("Maximum grade: ", snappedf(max_grade * 100.0, 0.01), "%")
    print("Grade position: ", max_grade_position)
    print("Minimum radius: ", snappedf(min_radius, 0.1), " m")
    print("Radius position: ", min_radius_position)

    check(max_grade <= MAX_GRADE, "Road grade")
    check(min_radius >= MIN_RADIUS, "Curve radius")


func check(condition: bool, description: String) -> void:
    checks += 1

    if condition:
        print("[PASS] ", description)
    else:
        failures += 1
        print("[FAIL] ", description)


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
