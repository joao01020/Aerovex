extends SceneTree

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var config := ChunkConfig.new()
    var registry := ObserverRegistry.new()

    check(registry.get_observer_count() == 0, "Empty registry")

    check(
        registry.get_required_chunks(config).is_empty(),
        "No initial requirements"
    )

    check(
        not registry.register_observer(null),
        "Null observer rejected"
    )

    check(
        not registry.register_observer(StreamingObserver.new()),
        "Unnamed observer rejected"
    )

    var player := StreamingObserver.new(&"player")
    var drone := StreamingObserver.new(&"drone")
    var mission := StreamingObserver.new(&"mission")

    drone.position = Vector3(36, 0, 0)

    mission.position = Vector3(360, 0, 360)
    mission.radius = 0

    check(registry.register_observer(player), "Register player")
    check(registry.register_observer(drone), "Register drone")
    check(registry.get_observer_count() == 2, "Two observers")

    check(registry.has_observer(&"player"), "Player registered")

    check(
        registry.get_observer(&"player") == player,
        "Observer identity preserved"
    )

    check(
        registry.get_observer(&"unknown") == null,
        "Missing observer"
    )

    check(
        not registry.register_observer(player),
        "Duplicate registration rejected"
    )

    check(
        not registry.register_observer(
            StreamingObserver.new(&"player")
        ),
        "Duplicate identifier rejected"
    )

    var requirements := registry.get_chunk_requirements(config)

    check(requirements.size() == 12, "Overlapping regions deduplicated")

    var shared: int = 0

    for owners in requirements.values():
        if owners.size() == 2:
            shared += 1

    check(shared == 6, "Six shared regions")

    check(
        &"player" in requirements[Vector2i.ZERO],
        "Shared region preserves player"
    )

    check(
        &"drone" in requirements[Vector2i.ZERO],
        "Shared region preserves drone"
    )

    check(
        requirements[Vector2i(-1, 0)] == [&"player"],
        "Player exclusive region"
    )

    check(
        requirements[Vector2i(2, 0)] == [&"drone"],
        "Drone exclusive region"
    )

    check(registry.register_observer(mission), "Register mission")

    check(
        registry.get_required_chunks(config).size() == 13,
        "Independent mission region"
    )

    drone.position = Vector3(360, 0, 0)

    check(
        registry.get_required_chunks(config).size() == 19,
        "Separated observers"
    )

    drone.enabled = false

    check(
        registry.get_required_chunks(config).size() == 10,
        "Disabled drone removed from requirements"
    )

    player.enabled = false

    check(
        registry.get_required_chunks(config) == [Vector2i(10, 10)],
        "Mission remains independent"
    )

    drone.enabled = true

    check(
        registry.get_required_chunks(config).size() == 10,
        "Drone reactivated"
    )

    player.enabled = true
    drone.position = Vector3.ZERO

    check(
        registry.get_required_chunks(config).size() == 10,
        "Complete overlap deduplicated"
    )

    drone.radius = -1

    check(
        registry.get_required_chunks(config).size() == 10,
        "Invalid observer ignored"
    )

    drone.radius = 1

    check(
        registry.unregister_observer(&"player"),
        "Remove player"
    )

    check(
        registry.get_required_chunks(config).size() == 10,
        "Drone preserves shared regions"
    )

    check(
        not registry.has_observer(&"player"),
        "Player removed"
    )

    check(
        not registry.unregister_observer(&"player"),
        "Repeated removal rejected"
    )

    check(
        registry.get_required_chunks(null).is_empty(),
        "Null configuration"
    )

    config.chunk_size = 0.0

    check(
        registry.get_required_chunks(config).is_empty(),
        "Invalid configuration"
    )

    config.chunk_size = 36.0

    check(registry.unregister_observer(&"drone"), "Remove drone")

    check(
        registry.get_required_chunks(config) == [Vector2i(10, 10)],
        "Mission survives drone removal"
    )

    check(registry.unregister_observer(&"mission"), "Remove mission")
    check(registry.get_observer_count() == 0, "Registry empty again")

    check(
        registry.get_required_chunks(config).is_empty(),
        "No remaining requirements"
    )

    print("[ObserverRegistry] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
