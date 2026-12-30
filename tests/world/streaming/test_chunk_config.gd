extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var config := ChunkConfig.new()

    check(config.is_valid(), "Default configuration")

    check(
        config.position_to_chunk(Vector3.ZERO) == Vector2i.ZERO,
        "World origin"
    )

    check(
        config.position_to_chunk(Vector3(17.99, 0, 0)) == Vector2i.ZERO,
        "Positive inner boundary"
    )

    check(
        config.position_to_chunk(Vector3(18, 0, 0)) == Vector2i(1, 0),
        "Positive outer boundary"
    )

    check(
        config.position_to_chunk(Vector3(-18, 0, 0)) == Vector2i.ZERO,
        "Negative inner boundary"
    )

    check(
        config.position_to_chunk(Vector3(-18.01, 0, 0)) == Vector2i(-1, 0),
        "Negative outer boundary"
    )

    check(
        config.position_to_chunk(Vector3(-72, 100, 72)) == Vector2i(-2, 2),
        "Negative and positive coordinates"
    )

    check(
        config.chunk_to_center(Vector2i(-2, 2)) == Vector3(-72, 0, 72),
        "Chunk center"
    )

    check(
        config.chunk_distance(Vector2i.ZERO, Vector2i(2, 3)) == 3,
        "Diagonal chunk distance"
    )

    for x in range(-5, 6):
        for z in range(-5, 6):
            var coordinate := Vector2i(x, z)

            check(
                config.position_to_chunk(
                    config.chunk_to_center(coordinate)
                ) == coordinate,
                "Coordinate round trip %s" % coordinate
            )

    config.chunk_size = 0.0
    check(not config.is_valid(), "Zero chunk size")

    config.chunk_size = -36.0
    check(not config.is_valid(), "Negative chunk size")

    config.chunk_size = INF
    check(not config.is_valid(), "Infinite chunk size")

    config.chunk_size = NAN
    check(not config.is_valid(), "NaN chunk size")

    print("[ChunkConfig] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
