extends SceneTree

const OfficeStorage = preload(
    "res://scripts/environment/props/office_storage.gd"
)

var passed: int = 0
var total: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
    total += 1

    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        print("[FAIL] ", label)


func run_tests() -> void:
    var expected_types: Array[String] = [
        "filing_cabinet",
        "bookshelf",
        "cupboard"
    ]

    var expected_dimensions: Array[Vector3] = [
        Vector3(0.48, 1.42, 0.62),
        Vector3(1.20, 2.0, 0.36),
        Vector3(1.0, 1.85, 0.48)
    ]

    for index in range(3):
        var storage := OfficeStorage.new()

        storage.storage_type = index
        storage.storage_seed = 2026 + index

        root.add_child(storage)

        var label := expected_types[index]

        check(
            storage.get_storage_type() == label,
            label + ": correct type"
        )

        check(
            storage.dimensions.is_equal_approx(
                expected_dimensions[index]
            ),
            label + ": correct dimensions"
        )

        check(
            storage.has_node("StorageCollision"),
            label + ": collision generated"
        )

        var visual_count: int = 0
        var instance_count: int = 0

        for child in storage.get_children():
            if child is MultiMeshInstance3D:
                visual_count += 1
                instance_count += (
                    child.multimesh.instance_count
                )

        check(
            visual_count > 0,
            label + ": visual batches generated"
        )

        check(
            instance_count > 10,
            label + ": detailed geometry generated"
        )

        var information := storage.get_information()

        check(
            information["type"] == label,
            label + ": information type"
        )

        check(
            information["seed"] == 2026 + index,
            label + ": information seed"
        )

        check(
            storage.batches.is_empty(),
            label + ": temporary batches released"
        )

        storage.free()

    print(
        "\nResults: %d/%d tests passed."
        % [passed, total]
    )

    call_deferred("finish_tests", 0 if passed == total else 1)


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
