extends SceneTree

const Config = preload(
    "res://scripts/world/streaming/chunk_hlod_config.gd"
)

const Builder = preload(
    "res://scripts/world/streaming/chunk_hlod_builder.gd"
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
    var config := Config.new()
    var builder := Builder.new()

    check(config.is_valid(), "Default configuration")
    check(builder.is_valid(), "Default builder")

    check(config.select_level(0.0) == 0, "Near level")
    check(config.select_level(71.0) == 0, "Near boundary")
    check(config.select_level(72.0) == 1, "Middle boundary")
    check(config.select_level(143.0) == 1, "Middle level")
    check(config.select_level(144.0) == 2, "Distant boundary")

    check(config.select_level(75.0, 0) == 0, "Full hysteresis")
    check(config.select_level(80.0, 0) == 1, "Full transition")
    check(config.select_level(65.0, 1) == 1, "Middle hysteresis")
    check(config.select_level(63.0, 1) == 0, "Return to full")

    check(config.select_level(150.0, 1) == 1, "Distant hysteresis")
    check(config.select_level(152.0, 1) == 2, "Distant transition")
    check(config.select_level(140.0, 2) == 2, "Distant retention")
    check(config.select_level(135.0, 2) == 1, "Return to middle")

    check(config.select_level(200.0, 0) == 2, "Direct distant")
    check(config.select_level(10.0, 2) == 0, "Direct full")
    check(config.select_level(INF) == 0, "Infinite fallback")
    check(config.select_level(NAN) == 0, "NaN fallback")

    var bounds := AABB(
        Vector3.ZERO,
        Vector3(10, 20, 10)
    )

    var positions: Array[Vector3] = [
        Vector3(5, 5, 5)
    ]

    check(
        config.get_nearest_distance(bounds, positions) == 0.0,
        "Observer inside bounds"
    )

    positions = [Vector3(5, 100, 5)]

    check(
        is_equal_approx(
            config.get_nearest_distance(bounds, positions),
            80.0
        ),
        "Altitude considered"
    )

    positions.append(Vector3(15, 5, 5))

    check(
        is_equal_approx(
            config.get_nearest_distance(bounds, positions),
            5.0
        ),
        "Nearest observer selected"
    )

    config.hysteresis = -1.0

    check(not config.is_valid(), "Invalid hysteresis")
    check(config.select_level(200.0) == 0, "Safe fallback")

    var source := MultiMeshInstance3D.new()
    source.name = "CityGeometryBatch_0_0"

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    batch.mesh = BoxMesh.new()
    batch.instance_count = 4

    var sizes: Array[Vector3] = [
        Vector3(10, 20, 10),
        Vector3(10, 0.5, 10),
        Vector3(1.5, 1.5, 0.06),
        Vector3(0.07, 2.0, 0.08)
    ]

    for index in range(sizes.size()):
        batch.set_instance_transform(
            index,
            Transform3D(
                Basis.IDENTITY.scaled(sizes[index]),
                Vector3(index * 12.0, 0, 0)
            )
        )

        batch.set_instance_color(index, Color.RED)

    source.multimesh = batch
    source.set_meta("chunk_coordinate", Vector2i.ZERO)

    var source_transforms: Array[Transform3D] = []
    var source_colors: Array[Color] = []

    for index in range(sizes.size()):
        source_transforms.append(
            Transform3D(
                Basis.IDENTITY.scaled(sizes[index]),
                Vector3(index * 12.0, 0, 0)
            )
        )

        source_colors.append(Color.RED)

    source.set_meta("source_transforms", source_transforms)
    source.set_meta("source_colors", source_colors)

    var middle := builder.build_batch(source, 1)
    var distant := builder.build_batch(source, 2)

    check(middle != null, "Middle batch generated")
    check(distant != null, "Distant batch generated")

    if middle != null:
        check(
            middle.multimesh.instance_count == 3,
            "Small frame removed"
        )

        check(not middle.visible, "Proxy initially hidden")

        check(
            middle.get_meta("source_colors")[0].is_equal_approx(
                source_colors[0]
            ),
            "Original color preserved"
        )

        middle.free()

    if distant != null:
        check(
            distant.multimesh.instance_count == 2,
            "Only substantial volumes retained"
        )

        check(
            distant.get_meta("source_transforms")[0].is_equal_approx(
                source_transforms[0]
            ),
            "Original structure preserved"
        )

        distant.free()

    check(
        source.multimesh.instance_count == 4,
        "Original geometry unchanged"
    )

    check(source.visible, "Original visibility unchanged")

    source.name = "CityWindowsBatch_0_0"

    check(
        builder.build_batch(source, 2) == null,
        "Distant windows omitted"
    )

    source.name = "ReflectiveGlassBatch_0_0"

    var glass := builder.build_batch(source, 1)

    check(glass != null, "Simplified glass generated")

    if glass != null:
        check(
            glass.material_override is StandardMaterial3D,
            "Expensive glass shader replaced"
        )

        glass.free()

    check(
        builder.build_batch(source, 2) == null,
        "Distant reflective glass omitted"
    )

    source.set_meta("global_batch", true)

    check(
        builder.build_batch(source, 1) == null,
        "Global geometry excluded"
    )

    source.free()

    print(
        "[ChunkHLOD] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
