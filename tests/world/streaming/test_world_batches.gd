extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const SpatialBatcher = preload(
    "res://scripts/world/streaming/spatial_batcher.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var batcher := SpatialBatcher.new()

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE

    var ground := Transform3D(
        Basis.IDENTITY.scaled(Vector3(172, 0.06, 172)),
        Vector3(0, -0.025, 0)
    )

    var building := Transform3D(
        Basis.IDENTITY.scaled(Vector3(20, 30, 20)),
        Vector3.ZERO
    )

    var tower := Transform3D(
        Basis.IDENTITY.scaled(Vector3(5, 100, 5)),
        Vector3(36, 0, 0)
    )

    check(
        batcher.is_oversized(mesh, ground, config),
        "Large ground classified as global"
    )

    check(
        not batcher.is_oversized(mesh, building, config),
        "Building classified as regional"
    )

    check(
        not batcher.is_oversized(mesh, tower, config),
        "Vertical height does not affect horizontal classification"
    )

    var transforms: Array[Transform3D] = [
        ground,
        building,
        tower
    ]

    var colors: Array[Color] = [
        Color.GRAY,
        Color.WHITE,
        Color.BLUE
    ]

    var parent := Node3D.new()
    root.add_child(parent)

    var count := batcher.create_world_batches(
        parent,
        "WorldTest",
        mesh,
        transforms,
        colors,
        config
    )

    check(count == 3, "All instances preserved")
    check(parent.get_child_count() == 3, "Three independent batches")

    var global_batch := parent.get_node_or_null(
        "WorldTest_Global"
    ) as MultiMeshInstance3D

    check(global_batch != null, "Global batch exists")

    if global_batch != null:
        check(
            global_batch.multimesh.instance_count == 1,
            "Only oversized instance in global batch"
        )

        check(
            global_batch.get_meta("global_batch", false),
            "Global metadata preserved"
        )

    var regional_count: int = 0

    for child in parent.get_children():
        if child.has_meta("chunk_coordinate"):
            regional_count += 1

        var visual := child as MultiMeshInstance3D

        check(
            visual.multimesh.mesh == mesh,
            "Shared mesh resource"
        )

    check(regional_count == 2, "Two regional batches")

    parent.free()

    print("[WorldBatches] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
