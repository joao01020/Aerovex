extends SceneTree

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

const LodInstance = preload(
    "res://scripts/environment/lod/lod_instance.gd"
)

const LodManager = preload(
    "res://scripts/environment/lod/lod_manager.gd"
)

var passed: int = 0
var failed: int = 0
var transitions: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func create_model(level: int) -> PackedScene:
    var model := Node3D.new()
    model.name = "Model_%d" % level

    var scene := PackedScene.new()
    var result := scene.pack(model)

    model.free()

    if result != OK:
        return null

    return scene


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := LodConfig.new()

    var scenes: Array[PackedScene] = [
        create_model(0),
        create_model(1),
        create_model(2)
    ]

    var instance := LodInstance.new()
    root.add_child(instance)

    var manager := LodManager.new()
    root.add_child(manager)
    manager.enabled = false

    instance.level_changed.connect(on_level_changed)

    check(
        instance.configure(scenes, config),
        "Configure valid instance"
    )

    check(
        instance.current_level == -1,
        "Initial level is unset"
    )

    check(
        instance.set_level(0),
        "Activate first model"
    )

    check(
        instance.current_level == 0,
        "First level selected"
    )

    check(
        instance.get_child_count() == 3,
        "All LOD models prepared"
    )

    var original_model := instance.get_child(0) as Node3D
    var original_id := original_model.get_instance_id()

    check(
        count_visible_models(instance) == 1,
        "Only one model visible"
    )

    check(
        not instance.set_level(0),
        "Ignore redundant transition"
    )

    check(
        not instance.set_level(-1),
        "Reject negative level"
    )

    check(
        not instance.set_level(3),
        "Reject unavailable level"
    )

    check(
        instance.set_level(2),
        "Switch to distant model"
    )

    check(
        instance.get_child_count() == 3,
        "Previous models retained"
    )

    check(
        not original_model.visible,
        "Previous model hidden"
    )

    check(
        count_visible_models(instance) == 1,
        "Only distant model visible"
    )

    check(
        instance.current_level == 2,
        "Distant level selected"
    )

    check(
        transitions == 2,
        "Transition signal count"
    )

    instance.position = Vector3(10, 0, 0)
    instance.scale = Vector3.ONE * 0.4
    instance.rotation.y = 1.2

    var original_transform := instance.transform

    check(
        instance.update_lod(Vector3(10, 0, 0)),
        "Select near model by distance"
    )

    check(
        instance.current_level == 0,
        "Near level selected"
    )

    check(
        instance.get_child(0).get_instance_id() == original_id,
        "Original model reused"
    )

    check(
        original_model.visible,
        "Original model visible again"
    )

    check(
        count_visible_models(instance) == 1,
        "Exactly one visible model after reuse"
    )

    check(
        instance.transform.is_equal_approx(
            original_transform
        ),
        "Preserve object transform"
    )

    manager.register_instance(instance)
    manager.register_instance(instance)

    check(
        int(manager.get_distribution().get(0, 0)) == 1,
        "Prevent duplicate registration"
    )

    manager.update_instances(Vector3(40, 0, 0))

    check(
        instance.current_level == 1,
        "Manager selects middle level"
    )

    check(
        manager.get_transition_count() == 1,
        "Manager counts transition"
    )

    manager.update_instances(Vector3(110, 0, 0))

    check(
        instance.current_level == 2,
        "Manager selects distant level"
    )

    check(
        int(manager.get_distribution().get(2, 0)) == 1,
        "Correct distant distribution"
    )

    manager.update_instances(Vector3(110, 0, 0))

    check(
        manager.get_transition_count() == 2,
        "Ignore unchanged level"
    )

    manager.reset_transition_count()

    check(
        manager.get_transition_count() == 0,
        "Reset transition counter"
    )

    manager.unregister_instance(instance)

    check(
        manager.get_distribution().is_empty(),
        "Unregister instance"
    )

    manager.register_instance(instance)
    instance.free()

    manager.update_instances(Vector3.ZERO)

    check(
        manager.get_distribution().is_empty(),
        "Remove invalid instance"
    )

    manager.clear_instances()

    check(
        manager.get_transition_count() == 0,
        "Clear manager state"
    )

    manager.free()

    await process_frame

    print("")
    print("===== LOD SYSTEM TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    call_deferred("finish_tests", 0 if failed == 0 else 1)


func on_level_changed(
    _previous: int,
    _current: int
) -> void:
    transitions += 1


func count_visible_models(instance: Node3D) -> int:
    var count := 0

    for child in instance.get_children():
        if child is Node3D and child.visible:
            count += 1

    return count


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
