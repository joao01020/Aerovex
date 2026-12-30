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

    var required_active := registry.register_chunk(
        Vector2i(0, 0)
    )

    var retained_active := registry.register_chunk(
        Vector2i(-2, 0)
    )

    var retained_loaded := registry.register_chunk(
        Vector2i(2, 0)
    )

    var retained_unloaded := registry.register_chunk(
        Vector2i(0, 2)
    )

    var distant_active := registry.register_chunk(
        Vector2i(-3, 0)
    )

    var distant_loaded := registry.register_chunk(
        Vector2i(3, 0)
    )

    var pinned_active := registry.register_chunk(
        Vector2i(20, 0)
    )

    var required_loaded := registry.register_chunk(
        Vector2i(1, 0)
    )

    var required_unloaded := registry.register_chunk(
        Vector2i(0, 1)
    )

    var retained_loading := registry.register_chunk(
        Vector2i(2, 2)
    )

    var retained_unloading := registry.register_chunk(
        Vector2i(-2, -2)
    )

    prepare_active(required_active)
    prepare_active(retained_active)
    prepare_active(distant_active)
    prepare_active(pinned_active)

    prepare_loaded(retained_loaded)
    prepare_loaded(distant_loaded)
    prepare_loaded(required_loaded)
    prepare_loaded(retained_unloading)

    check(
        retained_loading.transition_to(
            ChunkState.State.LOADING
        ),
        "Prepare retained loading region"
    )

    check(
        retained_unloading.transition_to(
            ChunkState.State.UNLOADING
        ),
        "Prepare retained unloading region"
    )

    check(
        pinned_active.pin(&"mission"),
        "Protect distant mission region"
    )

    var player := StreamingObserver.new(&"player")
    player.radius = 1

    check(
        observers.register_observer(player),
        "Register player"
    )

    var initial_distribution := (
        registry.get_state_distribution()
    )

    var plan := planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        required_active.get_coordinate() in plan["keep"],
        "Required active region preserved"
    )

    check(
        retained_active.get_coordinate() in plan["keep"],
        "Retained active region preserved"
    )

    check(
        not retained_active.get_coordinate()
        in plan["deactivate"],
        "Retained active region cannot deactivate"
    )

    check(
        not contains_coordinate(
            plan, retained_loaded.get_coordinate()
        ),
        "Retained loaded region preserves its state"
    )

    check(
        not contains_coordinate(
            plan, retained_unloaded.get_coordinate()
        ),
        "Retention does not request new loading"
    )

    check(
        not contains_coordinate(
            plan, retained_loading.get_coordinate()
        ),
        "Retention does not interfere with loading"
    )

    check(
        not contains_coordinate(
            plan, retained_unloading.get_coordinate()
        ),
        "Retention does not interfere with unloading"
    )

    check(
        plan["deactivate"] == [
            distant_active.get_coordinate()
        ],
        "Only distant active region deactivates"
    )

    check(
        plan["unload"] == [
            distant_loaded.get_coordinate()
        ],
        "Only distant loaded region unloads"
    )

    check(
        pinned_active.get_coordinate() in plan["keep"],
        "Distant mission remains protected"
    )

    check(
        plan["activate"] == [
            required_loaded.get_coordinate()
        ],
        "Required loaded region activates"
    )

    check(
        plan["load"] == [
            required_unloaded.get_coordinate()
        ],
        "Required unloaded region loads"
    )

    check(
        plan["pending"].is_empty(),
        "No required transitional regions"
    )

    check(
        has_unique_coordinates(plan),
        "No conflicting operations"
    )

    check(
        planner.create_plan(
            registry, observers, config, true, 1
        ) == plan,
        "Repeated planning is deterministic"
    )

    var zero_margin := planner.create_plan(
        registry, observers, config, true, 0
    )

    check(
        retained_active.get_coordinate()
        in zero_margin["deactivate"],
        "Zero margin permits deactivation"
    )

    check(
        retained_loaded.get_coordinate()
        in zero_margin["unload"],
        "Zero margin permits unloading"
    )

    var larger_margin := planner.create_plan(
        registry, observers, config, true, 2
    )

    check(
        larger_margin["deactivate"].is_empty(),
        "Larger margin preserves distant active region"
    )

    check(
        larger_margin["unload"].is_empty(),
        "Larger margin preserves distant loaded region"
    )

    check(
        distant_active.get_coordinate()
        in larger_margin["keep"],
        "Expanded retention keeps active region"
    )

    check(
        larger_margin["load"] == plan["load"],
        "Expanded retention does not increase loading"
    )

    check(
        larger_margin["activate"] == plan["activate"],
        "Expanded retention does not increase activation"
    )

    var disabled_plan := planner.create_plan(
        registry, observers, config, false, 1
    )

    check(
        disabled_plan["deactivate"].is_empty(),
        "Disabled unloading produces no deactivation"
    )

    check(
        disabled_plan["unload"].is_empty(),
        "Disabled unloading produces no unloading"
    )

    check(
        not retained_active.get_coordinate()
        in disabled_plan["keep"],
        "Disabled unloading preserves legacy behavior"
    )

    var invalid_margin := planner.create_plan(
        registry, observers, config, true, -1
    )

    check(
        invalid_margin["deactivate"].is_empty(),
        "Negative margin prevents deactivation"
    )

    check(
        invalid_margin["unload"].is_empty(),
        "Negative margin prevents unloading"
    )

    check(
        invalid_margin["load"] == plan["load"],
        "Negative margin preserves loading demand"
    )

    check(
        invalid_margin["activate"] == plan["activate"],
        "Negative margin preserves activation demand"
    )

    var drone := StreamingObserver.new(&"drone")
    drone.radius = 0
    drone.position = config.chunk_to_center(
        Vector2i(-4, 0)
    )

    check(
        observers.register_observer(drone),
        "Register independent drone"
    )

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        distant_active.get_coordinate() in plan["keep"],
        "Drone retention preserves distant active region"
    )

    check(
        not distant_active.get_coordinate()
        in plan["deactivate"],
        "Combined retention prevents deactivation"
    )

    check(
        distant_loaded.get_coordinate() in plan["unload"],
        "Unrelated distant loaded region can unload"
    )

    drone.enabled = false

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        distant_active.get_coordinate()
        in plan["deactivate"],
        "Disabled drone releases its retention"
    )

    player.position = Vector3(17.9, 0.0, 0.0)

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        retained_active.get_coordinate() in plan["keep"],
        "Region retained before boundary crossing"
    )

    player.position = Vector3(18.1, 0.0, 0.0)

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        retained_active.get_coordinate()
        in plan["deactivate"],
        "Region outside new retention becomes candidate"
    )

    check(
        retained_loaded.get_coordinate()
        in plan["activate"],
        "Retained loaded region activates when required"
    )

    player.position = Vector3(17.9, 0.0, 0.0)

    plan = planner.create_plan(
        registry, observers, config, true, 1
    )

    check(
        retained_active.get_coordinate() in plan["keep"],
        "Returning restores retention"
    )

    check(
        not retained_active.get_coordinate()
        in plan["deactivate"],
        "Returning cancels deactivation candidate"
    )

    check(
        registry.get_state_distribution()
        == initial_distribution,
        "Planner never modifies region states"
    )

    check(
        registry.get_chunk_count() == 11,
        "Planner preserves registry size"
    )

    check(
        pinned_active.get_pin_count() == 1,
        "Planner preserves mission protection"
    )

    check(
        has_unique_coordinates(plan),
        "Final plan has no conflicting operations"
    )

    print(
        "[StreamingPlannerRetention] Passed: ",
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
        "Complete region loading"
    )


func prepare_active(record: ChunkRecord) -> void:
    prepare_loaded(record)

    check(
        record.transition_to(ChunkState.State.ACTIVE),
        "Activate region"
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


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
