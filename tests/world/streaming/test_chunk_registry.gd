extends SceneTree

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var registry := ChunkRegistry.new()

    var center := Vector2i.ZERO
    var west := Vector2i(-1, 0)
    var east := Vector2i(1, 0)
    var missing := Vector2i(99, 99)

    check(registry.get_chunk_count() == 0, "Empty registry")
    check(registry.get_chunk(missing) == null, "Missing chunk")
    check(not registry.has_chunk(missing), "Missing coordinate")

    var a := registry.register_chunk(center)
    var b := registry.register_chunk(west)
    var c := registry.register_chunk(east)

    check(registry.get_chunk_count() == 3, "Three chunks")
    check(registry.has_chunk(center), "Center registered")
    check(registry.get_chunk(west) == b, "Record identity")
    check(registry.register_chunk(center) == a, "Duplicate identity")
    check(registry.get_chunk_count() == 3, "No duplicate records")
    check(registry.get_chunks().size() == 3, "All records returned")

    check(
        registry.get_chunks_by_state(
            ChunkState.State.UNLOADED
        ).size() == 3,
        "Initially unloaded"
    )

    check(a.transition_to(ChunkState.State.LOADING), "Center loading")
    check(a.transition_to(ChunkState.State.LOADED), "Center loaded")
    check(a.transition_to(ChunkState.State.ACTIVE), "Center active")

    check(b.transition_to(ChunkState.State.LOADING), "West loading")
    check(c.pin(&"mission"), "East pinned")

    var distribution := registry.get_state_distribution()

    check(distribution[ChunkState.State.ACTIVE] == 1, "Active count")
    check(distribution[ChunkState.State.LOADING] == 1, "Loading count")
    check(distribution[ChunkState.State.UNLOADED] == 1, "Unloaded count")
    check(distribution[ChunkState.State.LOADED] == 0, "Loaded count")
    check(distribution[ChunkState.State.UNLOADING] == 0, "Unloading count")

    check(
        registry.get_chunks_by_state(
            ChunkState.State.ACTIVE
        ) == [a],
        "Active record filter"
    )

    check(not registry.unregister_chunk(center), "Active removal rejected")
    check(not registry.unregister_chunk(west), "Loading removal rejected")
    check(not registry.unregister_chunk(east), "Pinned removal rejected")
    check(not registry.unregister_chunk(missing), "Missing removal rejected")

    check(c.unpin(&"mission"), "Release east")
    check(registry.unregister_chunk(east), "Remove unloaded east")

    check(
        b.transition_to(ChunkState.State.UNLOADED),
        "Cancel west loading"
    )

    check(registry.unregister_chunk(west), "Remove west")

    check(a.transition_to(ChunkState.State.LOADED), "Deactivate center")

    check(
        not registry.unregister_chunk(center),
        "Loaded removal rejected"
    )

    check(
        a.transition_to(ChunkState.State.UNLOADING),
        "Begin center unloading"
    )

    check(
        not registry.unregister_chunk(center),
        "Unloading removal rejected"
    )

    check(
        a.transition_to(ChunkState.State.UNLOADED),
        "Complete center unloading"
    )

    check(registry.unregister_chunk(center), "Remove center")
    check(registry.get_chunk_count() == 0, "Registry empty again")
    check(registry.get_chunks().is_empty(), "No remaining records")

    print("[ChunkRegistry] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
