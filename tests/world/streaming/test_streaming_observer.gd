extends SceneTree

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var config := ChunkConfig.new()
    var observer := StreamingObserver.new(&"player")

    check(observer.is_valid(), "Valid observer")
    check(observer.get_identifier() == &"player", "Identifier")
    check(observer.enabled, "Enabled by default")
    check(observer.radius == 1, "Default radius")

    var coordinates := observer.get_required_chunks(config)

    check(coordinates.size() == 9, "Default neighborhood")
    check(Vector2i.ZERO in coordinates, "Center included")

    for x in range(-1, 2):
        for z in range(-1, 2):
            check(
                Vector2i(x, z) in coordinates,
                "Neighbor included: %s" % Vector2i(x, z)
            )

    observer.radius = 0

    check(
        observer.get_required_chunks(config) == [Vector2i.ZERO],
        "Zero radius"
    )

    observer.position = Vector3(36, 0, -72)

    check(
        observer.get_required_chunks(config) == [Vector2i(1, -2)],
        "Observer movement"
    )

    observer.position.y = 150.0

    check(
        observer.get_required_chunks(config) == [Vector2i(1, -2)],
        "Altitude preserves horizontal coordinate"
    )

    observer.position = Vector3(17.99, 0, 0)

    check(
        observer.get_required_chunks(config) == [Vector2i.ZERO],
        "Before positive boundary"
    )

    observer.position.x = 18.0

    check(
        observer.get_required_chunks(config) == [Vector2i(1, 0)],
        "Positive boundary"
    )

    observer.position.x = -18.01

    check(
        observer.get_required_chunks(config) == [Vector2i(-1, 0)],
        "Negative boundary"
    )

    observer.radius = 2

    check(
        observer.get_required_chunks(config).size() == 25,
        "Radius two"
    )

    observer.radius = 3

    check(
        observer.get_required_chunks(config).size() == 49,
        "Radius three"
    )

    observer.enabled = false

    check(
        observer.get_required_chunks(config).is_empty(),
        "Disabled observer"
    )

    observer.enabled = true
    observer.radius = -1

    check(not observer.is_valid(), "Negative radius rejected")

    check(
        observer.get_required_chunks(config).is_empty(),
        "Invalid radius produces no requirements"
    )

    observer.radius = 1
    observer.position = Vector3(INF, 0, 0)

    check(not observer.is_valid(), "Infinite position rejected")

    check(
        observer.get_required_chunks(config).is_empty(),
        "Infinite position produces no requirements"
    )

    observer.position = Vector3(NAN, 0, 0)

    check(not observer.is_valid(), "NaN position rejected")

    observer.position = Vector3.ZERO

    check(
        observer.get_required_chunks(null).is_empty(),
        "Null configuration rejected"
    )

    config.chunk_size = 0.0

    check(
        observer.get_required_chunks(config).is_empty(),
        "Invalid configuration rejected"
    )

    var unnamed := StreamingObserver.new()

    check(not unnamed.is_valid(), "Empty identifier rejected")

    print("[StreamingObserver] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
