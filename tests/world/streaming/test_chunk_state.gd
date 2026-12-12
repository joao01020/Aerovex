extends SceneTree

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var states := [
        ChunkState.State.UNLOADED,
        ChunkState.State.LOADING,
        ChunkState.State.LOADED,
        ChunkState.State.ACTIVE,
        ChunkState.State.UNLOADING
    ]

    var allowed := {
        ChunkState.State.UNLOADED: [
            ChunkState.State.LOADING
        ],
        ChunkState.State.LOADING: [
            ChunkState.State.LOADED,
            ChunkState.State.UNLOADED
        ],
        ChunkState.State.LOADED: [
            ChunkState.State.ACTIVE,
            ChunkState.State.UNLOADING
        ],
        ChunkState.State.ACTIVE: [
            ChunkState.State.LOADED
        ],
        ChunkState.State.UNLOADING: [
            ChunkState.State.UNLOADED
        ]
    }

    for current in states:
        for target in states:
            var expected: bool = target in allowed[current]

            check(
                ChunkState.is_valid_transition(
                    current,
                    target
                ) == expected,
                "%s -> %s" % [
                    ChunkState.get_state_name(current),
                    ChunkState.get_state_name(target)
                ]
            )

    var names := [
        "UNLOADED",
        "LOADING",
        "LOADED",
        "ACTIVE",
        "UNLOADING"
    ]

    for index in range(states.size()):
        check(
            ChunkState.get_state_name(states[index]) == names[index],
            "State name preserved"
        )

    check(
        not ChunkState.is_valid_transition(-1, 0),
        "Invalid current state rejected"
    )

    check(
        not ChunkState.is_valid_transition(0, 99),
        "Invalid target state rejected"
    )

    check(
        ChunkState.get_state_name(99) == "UNKNOWN",
        "Unknown state handled"
    )

    print("[ChunkState] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
