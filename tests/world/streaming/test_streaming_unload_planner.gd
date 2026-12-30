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

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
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

    var player_region := registry.register_chunk(
        Vector2i(0, 0)
    )

    var drone_region := registry.register_chunk(
        Vector2i(5, 0)
    )

    var distant_active := registry.register_chunk(
        Vector2i(10, 0)
    )

    var distant_loaded := registry.register_chunk(
        Vector2i(11, 0)
    )

    var pinned_active := registry.register_chunk(
        Vector2i(20, 0)
    )

    var pinned_loaded := registry.register_chunk(
        Vector2i(21, 0)
    )

    var unloaded := registry.register_chunk(
        Vector2i(30, 0)
    )

    var loading := registry.register_chunk(
        Vector2i(31, 0)
    )

    var unloading := registry.register_chunk(
        Vector2i(32, 0)
    )

    prepare_active(player_region)
    prepare_active(drone_region)
    prepare_active(distant_active)
    prepare_active(pinned_active)

    prepare_loaded(distant_loaded)
    prepare_loaded(pinned_loaded)
    prepare_loaded(unloading)

    check(
        loading.transition_to(ChunkState.State.LOADING),
        "Prepare loading region"
    )

    check(
        unloading.transition_to(ChunkState.State.UNLOADING),
        "Prepare unloading region"
    )

    check(
        pinned_active.pin(&"mission"),
        "Protect active mission region"
    )

    check(
        pinned_active.pin(&"surveillance"),
        "Protect surveillance region"
    )

    check(
        pinned_loaded.pin(&"investigation"),
        "Protect loaded investigation region"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0
    player.position = config.chunk_to_center(
        player_region.get_coordinate()
    )

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.position = config.chunk_to_center(
        drone_region.get_coordinate()
    )

    check(
        observers.register_observer(player),
        "Player registered"
    )

    check(
        observers.register_observer(drone),
        "Drone registered"
    )

    var initial_distribution := registry.get_state_distribution()

    var legacy_plan := planner.create_plan(
        registry,
        observers,
        config
    )

    check(
        legacy_plan["deactivate"].is_empty(),
        "Deactivation disabled by default"
    )

    check(
        legacy_plan["unload"].is_empty(),
        "Unloading disabled by default"
    )

    var plan := planner.create_plan(
        registry,
        observers,
        config,
        true
    )

    check(
        plan["keep"].size() == 3,
        "Three active regions preserved"
    )

    check(
        player_region.get_coordinate() in plan["keep"],
        "Player region preserved"
    )

    check(
        drone_region.get_coordinate() in plan["keep"],
        "Drone region preserved"
    )

    check(
        pinned_active.get_coordinate() in plan["keep"],
        "Distant pinned region preserved"
    )

    check(
        plan["activate"] == [
            pinned_loaded.get_coordinate()
        ],
        "Pinned loaded region scheduled for activation"
    )

    check(
        plan["deactivate"] == [
            distant_active.get_coordinate()
        ],
        "Unrequired active region scheduled for deactivation"
    )

    check(
        plan["unload"] == [
            distant_loaded.get_coordinate()
        ],
        "Unrequired loaded region scheduled for unloading"
    )

    check(
        plan["load"].is_empty(),
        "No unnecessary loading"
    )

    check(
        plan["pending"].is_empty(),
        "No required pending regions"
    )

    check(
        not contains_coordinate(
            plan,
            unloaded.get_coordinate()
        ),
        "Unrequired unloaded region ignored"
    )

    check(
        not contains_coordinate(
            plan,
            loading.get_coordinate()
        ),
        "Unrequired loading region ignored"
    )

    check(
        not contains_coordinate(
            plan,
            unloading.get_coordinate()
        ),
        "Unrequired unloading region ignored"
    )

    check(
        registry.get_state_distribution() == initial_distribution,
        "Planning preserves all region states"
    )

    check(
        registry.get_chunk_count() == 9,
        "Planning preserves registry size"
    )

    check(
        pinned_active.get_pin_count() == 2,
        "Planning preserves multiple pins"
    )

    check(
        planner.create_plan(
            registry, observers, config, true
        ) == plan,
        "Repeated planning is deterministic"
    )

    drone.position = player.position

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        plan["keep"].count(
            player_region.get_coordinate()
        ) == 1,
        "Overlapping observers produce no duplicates"
    )

    check(
        drone_region.get_coordinate() in plan["deactivate"],
        "Previous drone region becomes unnecessary"
    )

    drone.position = config.chunk_to_center(
        drone_region.get_coordinate()
    )

    drone.enabled = false

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        drone_region.get_coordinate() in plan["deactivate"],
        "Disabled drone no longer requires its region"
    )

    check(
        player_region.get_coordinate() in plan["keep"],
        "Player remains independently protected"
    )

    drone.enabled = true

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        drone_region.get_coordinate() in plan["keep"],
        "Enabled drone restores demand"
    )

    check(
        not drone_region.get_coordinate() in plan["deactivate"],
        "Required drone region no longer deactivates"
    )

    player.position = config.chunk_to_center(
        distant_loaded.get_coordinate()
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        player_region.get_coordinate() in plan["deactivate"],
        "Previous player region becomes unnecessary"
    )

    check(
        distant_loaded.get_coordinate() in plan["activate"],
        "New player region scheduled for activation"
    )

    check(
        not distant_loaded.get_coordinate() in plan["unload"],
        "Required loaded region cannot unload"
    )

    player.position = config.chunk_to_center(
        unloaded.get_coordinate()
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        unloaded.get_coordinate() in plan["load"],
        "New unloaded region scheduled for loading"
    )

    check(
        distant_loaded.get_coordinate() in plan["unload"],
        "Previous loaded region becomes unnecessary"
    )

    player.position = config.chunk_to_center(
        loading.get_coordinate()
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        loading.get_coordinate() in plan["pending"],
        "Required loading region remains pending"
    )

    player.position = config.chunk_to_center(
        unloading.get_coordinate()
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        unloading.get_coordinate() in plan["pending"],
        "Required unloading region remains pending"
    )

    check(
        pinned_active.unpin(&"mission"),
        "Mission pin released"
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        pinned_active.get_coordinate() in plan["keep"],
        "Remaining surveillance pin preserves region"
    )

    check(
        pinned_active.unpin(&"surveillance"),
        "Final active region pin released"
    )

    check(
        pinned_loaded.unpin(&"investigation"),
        "Loaded region pin released"
    )

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        pinned_active.get_coordinate() in plan["deactivate"],
        "Previously pinned active region can deactivate"
    )

    check(
        pinned_loaded.get_coordinate() in plan["unload"],
        "Previously pinned loaded region can unload"
    )

    player.enabled = false
    drone.enabled = false

    plan = planner.create_plan(
        registry, observers, config, true
    )

    check(
        plan["deactivate"].is_empty(),
        "No observers prevents deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "No observers prevents unloading"
    )

    check(
        plan["load"].is_empty(),
        "No observers creates no loading demand"
    )

    check(
        plan["activate"].is_empty(),
        "No observers creates no activation demand"
    )

    check(
        registry.get_state_distribution() == initial_distribution,
        "Observer safety preserves all states"
    )

    var retained_plan := planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        retained_plan["deactivate"].is_empty(),
        "Spatial margin preserves observer safety"
    )

    check(
        retained_plan["unload"].is_empty(),
        "Spatial margin prevents unobserved unloading"
    )

    var disabled_override := planner.create_plan(
        registry, observers, config, false, 0, true
    )

    check(
        disabled_override["deactivate"].is_empty(),
        "Override cannot enable disabled deactivation"
    )

    check(
        disabled_override["unload"].is_empty(),
        "Override cannot enable disabled unloading"
    )

    var invalid_override := planner.create_plan(
        registry, observers, config, true, -1, true
    )

    check(
        invalid_override["deactivate"].is_empty(),
        "Override cannot bypass invalid retention margin"
    )

    check(
        invalid_override["unload"].is_empty(),
        "Invalid margin prevents forced unloading"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 0, true
    )

    check(
        plan["deactivate"].size() == 4,
        "All unprotected active regions become candidates"
    )

    check(
        plan["unload"].size() == 2,
        "All unprotected loaded regions become candidates"
    )

    check(plan["keep"].is_empty(), "No active demand")
    check(plan["load"].is_empty(), "No loading demand")
    check(plan["activate"].is_empty(), "No activation demand")
    check(plan["pending"].is_empty(), "No pending demand")

    check(
        has_unique_coordinates(plan),
        "No conflicting operations or duplicate coordinates"
    )

    check(
        registry.get_state_distribution() == initial_distribution,
        "All original states remain unchanged"
    )

    check(
        is_empty_plan(
            planner.create_plan(
                null, observers, config, true
            )
        ),
        "Null registry produces no operations"
    )

    check(
        is_empty_plan(
            planner.create_plan(
                registry, null, config, true
            )
        ),
        "Null observers produce no operations"
    )

    check(
        is_empty_plan(
            planner.create_plan(
                registry, observers, null, true
            )
        ),
        "Null configuration produces no operations"
    )

    config.chunk_size = 0.0

    check(
        is_empty_plan(
            planner.create_plan(
                registry, observers, config, true
            )
        ),
        "Invalid configuration produces no operations"
    )

    print(
        "[StreamingUnloadPlanner] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func prepare_loaded(record: ChunkRecord) -> void:
    check(
        record.transition_to(ChunkState.State.LOADING),
        "Prepare region loading"
    )

    check(
        record.transition_to(ChunkState.State.LOADED),
        "Prepare loaded region"
    )


func prepare_active(record: ChunkRecord) -> void:
    prepare_loaded(record)

    check(
        record.transition_to(ChunkState.State.ACTIVE),
        "Prepare active region"
    )


func contains_coordinate(
    plan: Dictionary,
    coordinate: Vector2i
) -> bool:
    for coordinates in plan.values():
        if coordinate in coordinates:
            return true

    return false


func has_unique_coordinates(plan: Dictionary) -> bool:
    var seen: Dictionary = {}

    for coordinates in plan.values():
        for coordinate in coordinates:
            if seen.has(coordinate):
                return false

            seen[coordinate] = true

    return true


func is_empty_plan(plan: Dictionary) -> bool:
    for coordinates in plan.values():
        if not coordinates.is_empty():
            return false

    return true


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
