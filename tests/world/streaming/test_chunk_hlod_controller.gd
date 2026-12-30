extends SceneTree

const Controller = preload(
    "res://scripts/world/streaming/chunk_hlod_controller.gd"
)

const Batcher = preload(
    "res://scripts/world/streaming/spatial_batcher.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var city := Node3D.new()
    root.add_child(city)

    var batcher := Batcher.new()
    var config := ChunkConfig.new()

    var transforms: Array[Transform3D] = [
        Transform3D(
            Basis.IDENTITY.scaled(Vector3(10, 20, 10)),
            Vector3.ZERO
        ),
        Transform3D(
            Basis.IDENTITY.scaled(Vector3(1.5, 1.5, 0.06)),
            Vector3(5, 3, 0)
        ),
        Transform3D(
            Basis.IDENTITY.scaled(Vector3(0.07, 2, 0.08)),
            Vector3(5, 3, 1)
        )
    ]

    var colors: Array[Color] = [
        Color.WHITE,
        Color.BLUE,
        Color.GRAY
    ]

    var count := batcher.create_world_batches(
        city,
        "CityGeometryBatch",
        BoxMesh.new(),
        transforms,
        colors,
        config
    )

    check(count == 3, "Source geometry created")

    var original := city.get_child(0) as MultiMeshInstance3D

    var body := StaticBody3D.new()
    city.add_child(body)

    var collider := CollisionShape3D.new()
    collider.shape = BoxShape3D.new()
    body.add_child(collider)

    var controller := Controller.new()

    check(controller.initialize(city), "HLOD initialized")
    check(not controller.initialize(city), "Duplicate initialization rejected")

    var container := city.get_node("RegionalHLOD")

    var middle := container.get_node(
        "CityGeometryBatch_0_0_HLOD1"
    ) as MultiMeshInstance3D

    var distant := container.get_node(
        "CityGeometryBatch_0_0_HLOD2"
    ) as MultiMeshInstance3D

    check(middle.multimesh.instance_count == 2, "Middle geometry reduced")
    check(distant.multimesh.instance_count == 1, "Distant geometry reduced")

    var positions: Array[Vector3] = [Vector3.ZERO]

    controller.update(positions, {})

    check(original.visible, "Near original visible")
    check(not middle.visible, "Near middle hidden")
    check(not distant.visible, "Near distant hidden")
    check(controller.get_level_distribution()[0] == 1, "Full level")

    positions = [Vector3(100, 0, 0)]
    controller.update(positions, {})

    check(not original.visible, "Middle original hidden")
    check(middle.visible, "Middle proxy visible")
    check(not distant.visible, "Middle distant hidden")
    check(controller.get_level_distribution()[1] == 1, "Middle level")

    positions = [Vector3(250, 0, 0)]
    controller.update(positions, {})

    check(not original.visible, "Distant original hidden")
    check(not middle.visible, "Distant middle hidden")
    check(distant.visible, "Distant proxy visible")
    check(controller.get_level_distribution()[2] == 1, "Distant level")

    positions.append(Vector3.ZERO)
    controller.update(positions, {})

    check(original.visible, "Nearest observer restores original")
    check(not distant.visible, "Distant proxy restored")

    var streamed_root := Node3D.new()
    city.add_child(streamed_root)

    var streamed := original.duplicate(0) as MultiMeshInstance3D
    streamed_root.add_child(streamed)

    original.hide()

    positions = [Vector3(250, 0, 0)]

    controller.update(
        positions,
        {Vector2i.ZERO: streamed_root}
    )

    check(not streamed.visible, "Streamed detail hidden")
    check(distant.visible, "Streamed distant proxy visible")
    check(not original.visible, "Original remains hidden")

    controller.restore_all()

    check(streamed.visible, "Streamed detail restored")
    check(not original.visible, "Original ownership preserved")
    check(not distant.visible, "Proxy hidden after restoration")

    streamed_root.free()
    original.show()

    controller.update(positions, {})

    check(distant.visible, "Fallback region simplified")
    check(is_instance_valid(body), "Collision body preserved")
    check(not collider.disabled, "Collision remains enabled")

    positions.clear()
    controller.update(positions, {})

    check(original.visible, "No observer restores full detail")
    check(not distant.visible, "No observer hides proxy")

    controller.shutdown()

    check(original.visible, "Shutdown restores original")
    check(original.multimesh.instance_count == 3, "Original geometry preserved")

    await process_frame

    check(
        city.get_node_or_null("RegionalHLOD") == null,
        "Proxy container released"
    )

    city.free()

    print(
        "[HLODController] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
