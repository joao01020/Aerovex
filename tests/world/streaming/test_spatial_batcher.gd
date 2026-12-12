extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const SpatialBatcher = preload(
    "res://scripts/world/streaming/spatial_batcher.gd"
)

var passed: int = 0
var failed: int = 0
var skipped: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var batcher := SpatialBatcher.new()

    var transforms: Array[Transform3D] = [
        Transform3D(Basis.IDENTITY, Vector3.ZERO),
        Transform3D(Basis.IDENTITY, Vector3(10, 2, 10)),
        Transform3D(Basis.IDENTITY, Vector3(-36, 0, 0)),
        Transform3D(Basis.IDENTITY, Vector3(36, 0, 0)),
        Transform3D(
            Basis(Vector3.UP, 0.75).scaled(Vector3(2, 3, 4)),
            Vector3(72, 5, -72)
        )
    ]

    var colors: Array[Color] = [
        Color.RED,
        Color.GREEN,
        Color.BLUE,
        Color.WHITE,
        Color.YELLOW
    ]

    var groups := batcher.partition(transforms, config)

    check(groups.size() == 4, "Four spatial groups")

    check(
        groups[Vector2i.ZERO].size() == 2,
        "Two instances in central chunk"
    )

    check(
        groups.has(Vector2i(-1, 0)),
        "Negative chunk"
    )

    check(
        groups.has(Vector2i(1, 0)),
        "Positive chunk"
    )

    var parent := Node3D.new()
    root.add_child(parent)

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE

    var count := batcher.create_batches(
        parent,
        "TestBatch",
        mesh,
        transforms,
        colors,
        config
    )

    check(count == transforms.size(), "Instance count preserved")
    check(parent.get_child_count() == 4, "Four regional batches")

    var seen: Dictionary = {}

    for child in parent.get_children():
        var visual := child as MultiMeshInstance3D

        check(visual != null, "Valid MultiMeshInstance3D")

        if visual == null:
            continue

        var coordinate: Vector2i = visual.get_meta("chunk_coordinate")
        var indices: Array = groups[coordinate]
        var batch := visual.multimesh

        check(batch.mesh == mesh, "Shared mesh resource")
        check(batch.use_colors, "Instance colors enabled")

        check(
            batch.instance_count == indices.size(),
            "Regional instance count"
        )

        for i in range(batch.instance_count):
            var source_index: int = indices[i]

            check(
                not seen.has(source_index),
                "No duplicated instance"
            )

            seen[source_index] = true

            if DisplayServer.get_name() != "headless":
                var reconstructed := (
                    visual.transform * batch.get_instance_transform(i)
                )

                check(
                    reconstructed.is_equal_approx(transforms[source_index]),
                    "Original transform preserved"
                )

                check(
                    batch.get_instance_color(i).is_equal_approx(
                        colors[source_index]
                    ),
                    "Original color preserved"
                )
            else:
                skipped += 2

    check(seen.size() == transforms.size(), "No missing instances")

    parent.free()

    var empty_parent := Node3D.new()
    root.add_child(empty_parent)

    var empty_transforms: Array[Transform3D] = []
    var empty_colors: Array[Color] = []

    check(
        batcher.create_batches(
            empty_parent,
            "EmptyBatch",
            mesh,
            empty_transforms,
            empty_colors,
            config
        ) == 0,
        "Empty input"
    )

    check(
        empty_parent.get_child_count() == 0,
        "No empty batches created"
    )

    check(
        batcher.create_batches(
            empty_parent,
            "UncoloredBatch",
            mesh,
            transforms,
            empty_colors,
            config
        ) == transforms.size(),
        "Uncolored instances"
    )

    for child in empty_parent.get_children():
        var visual := child as MultiMeshInstance3D

        check(
            not visual.multimesh.use_colors,
            "Colors disabled for uncolored batch"
        )

    empty_parent.free()

    config.chunk_size = 0.0

    check(
        batcher.partition(transforms, config).is_empty(),
        "Invalid configuration rejected"
    )

    print(
        "[SpatialBatcher] Passed: ", passed,
        " | Failed: ", failed,
        " | Skipped: ", skipped
    )

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
