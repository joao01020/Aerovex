extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const StreamingPlanner = preload(
    "res://scripts/world/streaming/streaming_planner.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var planner := StreamingPlanner.new()

    var plan := planner.create_plan(
        registry,
        observers,
        config
    )

    check(is_empty_plan(plan), "Empty initial plan")

    var unloaded := registry.register_chunk(Vector2i(0, 0))
    var loading := registry.register_chunk(Vector2i(1, 0))
    var loaded := registry.register_chunk(Vector2i(-1, 0))
    var active := registry.register_chunk(Vector2i(0, 1))
    var unloading := registry.register_chunk(Vector2i(0, -1))
    var distant := registry.register_chunk(Vector2i(10, 10))
    var pinned := registry.register_chunk(Vector2i(20, 20))

    check(
        loading.transition_to(ChunkState.State.LOADING),
        "Prepare loading chunk"
    )

    check(
        loaded.transition_to(ChunkState.State.LOADING),
        "Prepare loaded chunk"
    )

    check(
        loaded.transition_to(ChunkState.State.LOADED),
        "Complete loaded chunk"
    )

    check(
        active.transition_to(ChunkState.State.LOADING),
        "Prepare active chunk"
    )

    check(
        active.transition_to(ChunkState.State.LOADED),
        "Load active chunk"
    )

    check(
        active.transition_to(ChunkState.State.ACTIVE),
        "Activate chunk"
    )

    check(
        unloading.transition_to(ChunkState.State.LOADING),
        "Prepare unloading chunk"
    )

    check(
        unloading.transition_to(ChunkState.State.LOADED),
        "Load unloading chunk"
    )

    check(
        unloading.transition_to(ChunkState.State.UNLOADING),
        "Begin unloading"
    )

    check(pinned.pin(&"mission"), "Protect distant chunk")

    var player := StreamingObserver.new(&"player")

    check(
        observers.register_observer(player),
        "Register player"
    )

    var distribution_before := registry.get_state_distribution()

    plan = planner.create_plan(
        registry,
        observers,
        config
    )

    check(plan["load"].size() == 2, "Two load operations")

    check(
        unloaded.get_coordinate() in plan["load"],
        "Required unloaded chunk"
    )

    check(
        pinned.get_coordinate() in plan["load"],
        "Pinned distant chunk"
    )

    check(
        plan["activate"] == [loaded.get_coordinate()],
        "Loaded chunk activation"
    )

    check(
        plan["keep"] == [active.get_coordinate()],
        "Active chunk preserved"
    )

    check(plan["pending"].size() == 2, "Two pending chunks")

    check(
        loading.get_coordinate() in plan["pending"],
        "Loading chunk remains pending"
    )

    check(
        unloading.get_coordinate() in plan["pending"],
        "Unloading chunk remains pending"
    )

    check(
        not contains_coordinate(plan, distant.get_coordinate()),
        "Unrequired chunk ignored"
    )

    check(
        not contains_coordinate(plan, Vector2i(1, 1)),
        "Unregistered chunk ignored"
    )

    check(
        registry.get_state_distribution() == distribution_before,
        "Planner preserves chunk states"
    )

    check(
        registry.get_chunk_count() == 7,
        "Planner preserves registry size"
    )

    check(pinned.get_pin_count() == 1, "Planner preserves pins")

    var drone := StreamingObserver.new(&"drone")

    check(
        observers.register_observer(drone),
        "Register overlapping drone"
    )

    var overlapping_plan := planner.create_plan(
        registry,
        observers,
        config
    )

    check(
        overlapping_plan == plan,
        "Overlapping observers produce no duplicates"
    )

    player.enabled = false
    drone.enabled = false

    plan = planner.create_plan(
        registry,
        observers,
        config
    )

    check(
        plan["load"] == [pinned.get_coordinate()],
        "Pinned chunk remains required"
    )

    check(plan["activate"].is_empty(), "No activation required")
    check(plan["keep"].is_empty(), "No active requirements")
    check(plan["pending"].is_empty(), "No pending requirements")

    check(pinned.unpin(&"mission"), "Release mission pin")

    plan = planner.create_plan(
        registry,
        observers,
        config
    )

    check(is_empty_plan(plan), "No remaining requirements")

    player.enabled = true
    player.position = Vector3(360, 0, 360)

    plan = planner.create_plan(
        registry,
        observers,
        config
    )

    check(
        plan["load"] == [distant.get_coordinate()],
        "Movement updates load requirements"
    )

    check(
        is_empty_plan(planner.create_plan(null, observers, config)),
        "Null chunk registry"
    )

    check(
        is_empty_plan(planner.create_plan(registry, null, config)),
        "Null observer registry"
    )

    check(
        is_empty_plan(planner.create_plan(registry, observers, null)),
        "Null configuration"
    )

    config.chunk_size = 0.0

    check(
        is_empty_plan(planner.create_plan(registry, observers, config)),
        "Invalid configuration"
    )

    print("[StreamingPlanner] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func is_empty_plan(plan: Dictionary) -> bool:
    for coordinates in plan.values():
        if not coordinates.is_empty():
            return false

    return true


func contains_coordinate(
    plan: Dictionary,
    coordinate: Vector2i
) -> bool:
    for coordinates in plan.values():
        if coordinate in coordinates:
            return true

    return false


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
