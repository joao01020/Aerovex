extends SceneTree

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

var passed: int = 0
var failed: int = 0
var events: Array = []


func _initialize() -> void:
    var coordinate := Vector2i(-2, 3)
    var record := ChunkRecord.new(coordinate)

    record.state_changed.connect(on_state_changed)

    check(record.get_coordinate() == coordinate, "Coordinate")
    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Initial state"
    )

    check(not record.is_pinned(), "Initially unpinned")
    check(record.get_pin_count() == 0, "Initial pin count")

    check(
        not record.transition_to(ChunkState.State.ACTIVE),
        "Direct activation rejected"
    )

    check(events.is_empty(), "Rejected transition emits no signal")

    check(
        record.transition_to(ChunkState.State.LOADING),
        "Begin loading"
    )

    check(
        record.transition_to(ChunkState.State.LOADED),
        "Complete loading"
    )

    check(
        record.transition_to(ChunkState.State.ACTIVE),
        "Activate chunk"
    )

    check(record.pin(&"player"), "Player pin")
    check(record.pin(&"drone"), "Drone pin")
    check(record.pin(&"mission"), "Mission pin")

    check(record.get_pin_count() == 3, "Three independent pins")
    check(record.is_pinned(), "Chunk protected")

    check(not record.pin(&"player"), "Duplicate pin rejected")
    check(not record.pin(&""), "Empty owner rejected")

    check(
        not record.transition_to(ChunkState.State.UNLOADING),
        "Active chunk cannot unload directly"
    )

    check(
        record.transition_to(ChunkState.State.LOADED),
        "Deactivate chunk"
    )

    check(
        not record.transition_to(ChunkState.State.UNLOADING),
        "Pinned chunk cannot unload"
    )

    check(record.unpin(&"player"), "Release player pin")
    check(record.is_pinned(), "Other owners preserve protection")

    check(record.unpin(&"drone"), "Release drone pin")
    check(record.get_pin_count() == 1, "Mission pin remains")

    check(
        not record.transition_to(ChunkState.State.UNLOADING),
        "Mission prevents unloading"
    )

    check(record.unpin(&"mission"), "Release mission pin")
    check(not record.is_pinned(), "All pins released")
    check(not record.unpin(&"unknown"), "Unknown owner rejected")

    check(
        record.transition_to(ChunkState.State.UNLOADING),
        "Begin unloading"
    )

    check(
        not record.pin(&"player"),
        "New pin rejected during unloading"
    )

    check(
        record.transition_to(ChunkState.State.UNLOADED),
        "Complete unloading"
    )

    check(events.size() == 6, "Six valid transition events")

    check(
        events.front() == [
            coordinate,
            ChunkState.State.UNLOADED,
            ChunkState.State.LOADING
        ],
        "First transition event"
    )

    check(
        events.back() == [
            coordinate,
            ChunkState.State.UNLOADING,
            ChunkState.State.UNLOADED
        ],
        "Final transition event"
    )

    check(
        record.transition_to(ChunkState.State.LOADING),
        "Reload chunk"
    )

    check(
        record.transition_to(ChunkState.State.UNLOADED),
        "Cancel loading"
    )

    check(events.size() == 8, "Reload and cancellation events")

    print("[ChunkRecord] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func on_state_changed(
    coordinate: Vector2i,
    previous: int,
    current: int
) -> void:
    events.append([coordinate, previous, current])


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
