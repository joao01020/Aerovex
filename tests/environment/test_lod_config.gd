extends SceneTree

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := LodConfig.new()

    check(config.is_valid(), "Default configuration")
    check(config.get_level_count() == 3, "Level count")

    check(config.select_level(0.0) == 0, "Near distance")
    check(config.select_level(19.0) == 0, "Near boundary")
    check(config.select_level(20.0) == 1, "Middle boundary")
    check(config.select_level(49.0) == 1, "Middle distance")
    check(config.select_level(50.0) == 2, "Far boundary")
    check(config.select_level(100.0) == 2, "Far distance")

    check(config.select_level(24.0, 0) == 0, "Keep near LOD")
    check(config.select_level(25.0, 0) == 1, "Leave near LOD")
    check(config.select_level(15.0, 1) == 1, "Keep middle LOD")
    check(config.select_level(14.0, 1) == 0, "Enter near LOD")

    check(config.select_level(54.0, 1) == 1, "Keep middle range")
    check(config.select_level(55.0, 1) == 2, "Enter far LOD")
    check(config.select_level(45.0, 2) == 2, "Keep far LOD")
    check(config.select_level(44.0, 2) == 1, "Leave far LOD")

    check(config.select_level(100.0, 0) == 2, "Skip middle LOD")
    check(config.select_level(0.0, 2) == 0, "Return directly")
    check(config.select_level(-10.0) == 0, "Negative distance")
    check(config.select_level(30.0, 99) == 1, "Invalid level")

    config.hysteresis = -1.0
    check(not config.is_valid(), "Reject negative hysteresis")

    config.hysteresis = 5.0
    config.distances = PackedFloat32Array([50.0, 20.0])
    check(not config.is_valid(), "Reject unordered distances")

    config.distances = PackedFloat32Array([20.0, 25.0])
    check(not config.is_valid(), "Reject overlapping ranges")

    print("")
    print("===== LOD CONFIG TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    call_deferred("finish_tests", 0 if failed == 0 else 1)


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
