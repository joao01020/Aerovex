extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var config := ChunkConfig.new()
    var observers := ObserverRegistry.new()

    var player := StreamingObserver.new(&"player")
    player.radius = 1

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 2

    var required := player.get_required_chunks(config)
    var retained := player.get_retained_chunks(config)

    check(required.size() == 9, "Player demand size")
    check(retained.size() == 25, "Player retention size")

    check(
        contains_all(retained, required),
        "Retention includes all required regions"
    )

    check(
        has_unique_coordinates(retained),
        "Player retention has no duplicates"
    )

    check(
        Vector2i(2, 2) in retained,
        "Retention includes diagonal boundary"
    )

    check(
        Vector2i(-2, -2) in retained,
        "Retention includes negative boundary"
    )

    check(
        not Vector2i(3, 0) in retained,
        "Region outside retention excluded"
    )

    check(
        not Vector2i(2, 0) in required,
        "Retention does not expand loading demand"
    )

    check(
        player.get_retained_chunks(config, 0) == required,
        "Zero margin matches original demand"
    )

    check(
        player.get_retained_chunks(config, 2).size() == 49,
        "Custom retention margin"
    )

    check(
        player.get_retained_chunks(config, -1).is_empty(),
        "Negative margin rejected"
    )

    check(
        player.get_retained_chunks(null).is_empty(),
        "Null configuration rejected"
    )

    check(
        player.radius == 1,
        "Retention preserves observer radius"
    )

    check(
        player.position == Vector3.ZERO,
        "Retention preserves observer position"
    )

    check(
        player.get_required_chunks(config) == required,
        "Original loading demand unchanged"
    )

    check(
        drone.get_required_chunks(config).size() == 25,
        "Drone demand size"
    )

    check(
        drone.get_retained_chunks(config).size() == 49,
        "Drone retention size"
    )

    check(
        has_unique_coordinates(
            drone.get_retained_chunks(config)
        ),
        "Drone retention has no duplicates"
    )

    player.enabled = false

    check(
        player.get_retained_chunks(config).is_empty(),
        "Disabled observer has no retention"
    )

    player.enabled = true
    player.radius = -1

    check(
        player.get_retained_chunks(config).is_empty(),
        "Invalid observer radius rejected"
    )

    player.radius = 1
    player.position = Vector3(INF, 0.0, 0.0)

    check(
        player.get_retained_chunks(config).is_empty(),
        "Non-finite position rejected"
    )

    player.position = Vector3.ZERO

    var invalid_observer := StreamingObserver.new()

    check(
        invalid_observer.get_retained_chunks(config).is_empty(),
        "Invalid observer identifier rejected"
    )

    check(
        observers.get_chunk_retention(config).is_empty(),
        "Empty registry has no retention"
    )

    check(
        observers.register_observer(player),
        "Register player"
    )

    check(
        observers.register_observer(drone),
        "Register drone"
    )

    var retention := observers.get_chunk_retention(config)

    check(
        retention.size() == 49,
        "Overlapping retention areas merged"
    )

    check(
        retention[Vector2i.ZERO].size() == 2,
        "Shared region has two retention owners"
    )

    check(
        &"player" in retention[Vector2i.ZERO],
        "Shared region includes player"
    )

    check(
        &"drone" in retention[Vector2i.ZERO],
        "Shared region includes drone"
    )

    check(
        retention[Vector2i(3, 0)] == [&"drone"],
        "Outer region retained only by drone"
    )

    check(
        observers.get_chunk_retention(config, 0)
        == observers.get_chunk_requirements(config),
        "Zero margin matches combined demand"
    )

    check(
        observers.get_chunk_retention(config) == retention,
        "Repeated retention calculation is deterministic"
    )

    drone.position = config.chunk_to_center(
        Vector2i(10, 0)
    )

    retention = observers.get_chunk_retention(config)

    check(
        retention.size() == 74,
        "Separated retention areas combined"
    )

    check(
        retention[Vector2i.ZERO] == [&"player"],
        "Player region independently retained"
    )

    check(
        retention[Vector2i(10, 0)] == [&"drone"],
        "Drone region independently retained"
    )

    check(
        not retention.has(Vector2i(5, 0)),
        "Gap between observers excluded"
    )

    drone.enabled = false

    retention = observers.get_chunk_retention(config)

    check(
        retention.size() == 25,
        "Disabled drone removes its retention area"
    )

    check(
        not retention.has(Vector2i(10, 0)),
        "Previous drone region no longer retained"
    )

    drone.enabled = true

    check(
        observers.get_chunk_retention(config).size() == 74,
        "Enabled drone restores retention"
    )

    player.enabled = false
    drone.enabled = false

    check(
        observers.get_chunk_retention(config).is_empty(),
        "Disabled observers produce no retention"
    )

    player.enabled = true

    # Cross the boundary between adjacent regions.
    player.position = Vector3(17.9, 0.0, 0.0)

    var before := player.get_retained_chunks(config)

    check(
        Vector2i.ZERO in player.get_required_chunks(config),
        "Original region required before crossing"
    )

    player.position = Vector3(18.1, 0.0, 0.0)

    var after := player.get_retained_chunks(config)

    check(
        before.size() == after.size(),
        "Boundary crossing preserves retention size"
    )

    check(
        not Vector2i(-1, 0) in player.get_required_chunks(config),
        "Previous outer region no longer required"
    )

    check(
        Vector2i(-1, 0) in after,
        "Previous outer region remains retained"
    )

    check(
        not Vector2i(-2, 0) in after,
        "Region beyond retention boundary excluded"
    )

    player.position = Vector3(17.9, 0.0, 0.0)

    check(
        player.get_retained_chunks(config) == before,
        "Returning across boundary restores retention"
    )

    player.position = Vector3(-18.1, 0.0, 0.0)

    check(
        Vector2i(-3, 0) in player.get_retained_chunks(config),
        "Negative boundary retention"
    )

    player.radius = 0

    check(
        player.get_required_chunks(config).size() == 1,
        "Zero-radius observer demand"
    )

    check(
        player.get_retained_chunks(config).size() == 9,
        "Zero-radius observer retention"
    )

    check(
        observers.get_chunk_retention(config, -1).is_empty(),
        "Registry rejects negative margin"
    )

    check(
        observers.get_chunk_retention(null).is_empty(),
        "Registry rejects null configuration"
    )

    config.chunk_size = 0.0

    check(
        player.get_retained_chunks(config).is_empty(),
        "Observer rejects invalid configuration"
    )

    check(
        observers.get_chunk_retention(config).is_empty(),
        "Registry rejects invalid configuration"
    )

    check(
        observers.get_observer_count() == 2,
        "Retention preserves observer registry"
    )

    print(
        "[StreamingSpatialHysteresis] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func contains_all(
    container: Array[Vector2i],
    coordinates: Array[Vector2i]
) -> bool:
    for coordinate in coordinates:
        if not coordinate in container:
            return false

    return true


func has_unique_coordinates(
    coordinates: Array[Vector2i]
) -> bool:
    var seen: Dictionary = {}

    for coordinate in coordinates:
        if seen.has(coordinate):
            return false

        seen[coordinate] = true

    return true


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
