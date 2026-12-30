extends SceneTree

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

var passed: int = 0
var failed: int = 0

var nested_attempted: bool = false
var nested_result: bool = false
var signal_count: int = 0


func _initialize() -> void:
    var record := ChunkRecord.new(Vector2i.ZERO)

    record.state_changed.connect(
        func(
            _coordinate: Vector2i,
            _previous: int,
            current: int
        ) -> void:
            signal_count += 1

            if current == ChunkState.State.LOADING:
                nested_attempted = true
                nested_result = record.transition_to(
                    ChunkState.State.LOADED
                )
    )

    check(
        record.transition_to(ChunkState.State.LOADING),
        "Initial transition succeeds"
    )

    check(
        nested_attempted,
        "Nested transition attempted"
    )

    check(
        not nested_result,
        "Nested transition rejected"
    )

    check(
        record.get_state() == ChunkState.State.LOADING,
        "Original target state preserved"
    )

    check(
        signal_count == 1,
        "Only one state change emitted"
    )

    check(
        record.transition_to(ChunkState.State.LOADED),
        "Sequential transition remains available"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Sequential target state reached"
    )

    check(
        signal_count == 2,
        "Sequential signal emitted"
    )

    print(
        "[ChunkRecordReentrancy] Passed: ",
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
