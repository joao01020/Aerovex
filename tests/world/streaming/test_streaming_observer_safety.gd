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

    var a := Vector2i(0, 0)
    var b := Vector2i(5, 0)

    var active := registry.register_chunk(a)
    var loaded := registry.register_chunk(b)

    check(
        active.transition_to(ChunkState.State.LOADING),
        "Prepare active region"
    )

    check(
        active.transition_to(ChunkState.State.LOADED),
        "Load active region"
    )

    check(
        active.transition_to(ChunkState.State.ACTIVE),
        "Activate region"
    )

    check(
        loaded.transition_to(ChunkState.State.LOADING),
        "Prepare loaded region"
    )

    check(
        loaded.transition_to(ChunkState.State.LOADED),
        "Complete loaded region"
    )

    var initial_distribution := (
        registry.get_state_distribution()
    )

    var plan := planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Empty observer registry prevents deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "Empty observer registry prevents unloading"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 0

    check(
        observers.register_observer(player),
        "Register valid player"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        a in plan["keep"],
        "Zero-radius observer preserves current region"
    )

    check(
        b in plan["unload"],
        "Valid observer permits distant unloading"
    )

    player.radius = -1

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Invalid radius prevents deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "Invalid radius prevents unloading"
    )

    player.radius = 0
    player.position = Vector3(INF, 0.0, 0.0)

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Infinite position prevents deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "Infinite position prevents unloading"
    )

    player.position = Vector3(NAN, 0.0, 0.0)

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "NaN position prevents deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "NaN position prevents unloading"
    )

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.position = config.chunk_to_center(b)

    check(
        observers.register_observer(drone),
        "Register independent valid drone"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        a in plan["deactivate"],
        "Valid drone permits distant deactivation"
    )

    check(
        b in plan["activate"],
        "Valid drone preserves its own demand"
    )

    drone.enabled = false

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Disabled drone and invalid player prevent release"
    )

    check(
        plan["unload"].is_empty(),
        "No valid observers prevents unloading"
    )

    check(
        active.pin(&"mission"),
        "Protect active mission region"
    )

    check(
        loaded.pin(&"surveillance"),
        "Protect loaded surveillance region"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1, true
    )

    check(
        plan["deactivate"].is_empty(),
        "Explicit override cannot bypass active pin"
    )

    check(
        plan["unload"].is_empty(),
        "Explicit override cannot bypass loaded pin"
    )

    check(
        a in plan["keep"],
        "Pinned active region remains protected"
    )

    check(
        b in plan["activate"],
        "Pinned loaded region remains required"
    )

    check(
        active.unpin(&"mission"),
        "Release mission pin"
    )

    check(
        loaded.unpin(&"surveillance"),
        "Release surveillance pin"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Released pin does not bypass observer safety"
    )

    check(
        plan["unload"].is_empty(),
        "Unpinned loaded region remains protected"
    )

    player.position = Vector3.ZERO

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        a in plan["keep"],
        "Recovered player restores active demand"
    )

    check(
        b in plan["unload"],
        "Recovered observer restores unloading eligibility"
    )

    check(
        observers.unregister_observer(&"player"),
        "Remove player observer"
    )

    check(
        observers.unregister_observer(&"drone"),
        "Remove drone observer"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        plan["deactivate"].is_empty(),
        "Removing all observers suspends deactivation"
    )

    check(
        plan["unload"].is_empty(),
        "Removing all observers suspends unloading"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1, true
    )

    check(
        a in plan["deactivate"],
        "Explicit authorization permits deactivation"
    )

    check(
        b in plan["unload"],
        "Explicit authorization permits unloading"
    )

    check(
        registry.get_state_distribution()
        == initial_distribution,
        "Safety planning never modifies region states"
    )

    check(
        registry.get_chunk_count() == 2,
        "Safety planning preserves registry size"
    )

    print(
        "[StreamingObserverSafety] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
