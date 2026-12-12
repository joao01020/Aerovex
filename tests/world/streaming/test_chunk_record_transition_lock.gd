extends SceneTree

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

var passed: int = 0
var failed: int = 0

var signal_count: int = 0
var nested_attempted: bool = false
var nested_transition: bool = false
var nested_release: bool = false
var nested_acquired: bool = false


func _initialize() -> void:
    var record := ChunkRecord.new(Vector2i(2, -3))
    var foreign_record := ChunkRecord.new(Vector2i(4, 5))

    var token := record.acquire_transition_lock()
    var foreign_token := foreign_record.acquire_transition_lock()

    check(
        token != null,
        "Transition token acquired"
    )

    check(
        foreign_token != null and foreign_token != token,
        "Independent records have distinct tokens"
    )

    if token == null or foreign_token == null:
        finish()
        return

    check(
        record.acquire_transition_lock() == null,
        "Duplicate lock acquisition rejected"
    )

    check(
        not record.transition_to(ChunkState.State.LOADING),
        "Unauthorized transition rejected"
    )

    check(
        not record.transition_to(
            ChunkState.State.LOADING,
            foreign_token
        ),
        "Foreign token rejected"
    )

    check(
        not record.release_transition_lock(foreign_token),
        "Foreign token cannot release lock"
    )

    check(
        not record.release_transition_lock(null),
        "Null token cannot release lock"
    )

    check(
        not record.transition_to(
            ChunkState.State.ACTIVE,
            token
        ),
        "Token cannot bypass state machine"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Rejected operations preserve state"
    )

    var callback := func(
        _coordinate: Vector2i,
        _previous: int,
        current: int
    ) -> void:
        signal_count += 1

        if current != ChunkState.State.LOADING:
            return

        nested_attempted = true

        nested_transition = record.transition_to(
            ChunkState.State.LOADED,
            token
        )

        nested_release = record.release_transition_lock(
            token
        )

        nested_acquired = (
            record.acquire_transition_lock() != null
        )

    record.state_changed.connect(callback)

    check(
        record.transition_to(
            ChunkState.State.LOADING,
            token
        ),
        "Authorized transition succeeds"
    )

    check(
        nested_attempted,
        "Nested operations attempted"
    )

    check(
        not nested_transition,
        "Nested authorized transition rejected"
    )

    check(
        not nested_release,
        "Lock release during signal rejected"
    )

    check(
        not nested_acquired,
        "Lock acquisition during signal rejected"
    )

    check(
        record.get_state() == ChunkState.State.LOADING,
        "Original transition state preserved"
    )

    check(
        signal_count == 1,
        "Only one transition signal emitted"
    )

    record.state_changed.disconnect(callback)

    check(
        record.transition_to(
            ChunkState.State.LOADED,
            token
        ),
        "Sequential authorized transition succeeds"
    )

    check(
        record.pin(&"mission"),
        "Mission pin acquired"
    )

    check(
        not record.transition_to(
            ChunkState.State.UNLOADING,
            token
        ),
        "Token cannot bypass mission pin"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Pinned record remains loaded"
    )

    check(
        record.unpin(&"mission"),
        "Mission pin released"
    )

    check(
        record.release_transition_lock(token),
        "Correct token releases lock"
    )

    check(
        not record.release_transition_lock(token),
        "Expired token cannot release lock"
    )

    check(
        not record.transition_to(
            ChunkState.State.ACTIVE,
            token
        ),
        "Expired token cannot authorize transition"
    )

    check(
        record.transition_to(ChunkState.State.ACTIVE),
        "Normal transition restored after release"
    )

    var new_token := record.acquire_transition_lock()

    check(
        new_token != null and new_token != token,
        "New lock receives distinct token"
    )

    check(
        not record.transition_to(
            ChunkState.State.LOADED,
            token
        ),
        "Old token cannot authorize new transaction"
    )

    check(
        record.transition_to(
            ChunkState.State.LOADED,
            new_token
        ),
        "New token authorizes transition"
    )

    check(
        record.release_transition_lock(new_token),
        "New lock released successfully"
    )

    check(
        foreign_record.release_transition_lock(foreign_token),
        "Independent lock released successfully"
    )

    finish()


func finish() -> void:
    print(
        "[ChunkRecordTransitionLock] Passed: ",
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
