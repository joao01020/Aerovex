extends SceneTree

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const StreamingRetentionPolicy = preload(
    "res://scripts/world/streaming/streaming_retention_policy.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var registry := ChunkRegistry.new()
    var policy := StreamingRetentionPolicy.new()

    var a := Vector2i(0, 0)
    var b := Vector2i(5, 0)
    var c := Vector2i(-5, 0)
    var d := Vector2i(10, 0)
    var e := Vector2i(11, 0)
    var missing := Vector2i(99, 99)

    var active := registry.register_chunk(a)
    var loaded := registry.register_chunk(b)
    var unloaded := registry.register_chunk(c)
    var loading := registry.register_chunk(d)
    var unloading := registry.register_chunk(e)

    prepare_active(active)
    prepare_loaded(loaded)
    prepare_loaded(unloading)

    check(
        loading.transition_to(ChunkState.State.LOADING),
        "Prepare loading region"
    )

    check(
        unloading.transition_to(ChunkState.State.UNLOADING),
        "Prepare unloading region"
    )

    var candidates: Array[Vector2i] = [a, b]
    var empty: Array[Vector2i] = []

    check(policy.is_valid(), "Default policy is valid")
    check(policy.grace_period == 3.0, "Default grace period")
    check(policy.get_tracked_count() == 0, "Empty history")
    check(not policy.can_release(active), "Untracked region rejected")
    check(not policy.can_release(null), "Null record rejected")

    check(
        policy.update(registry, candidates, 10.0),
        "First observation accepted"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "First observation starts at zero"
    )

    check(
        policy.get_elapsed(b) == 0.0,
        "Second region starts independently"
    )

    check(
        policy.get_tracked_count() == 2,
        "Two candidates tracked"
    )

    check(
        not policy.can_release(active),
        "First observation cannot release"
    )

    check(
        policy.update(registry, candidates, 1.0),
        "Accumulate first second"
    )

    check(
        is_equal_approx(policy.get_elapsed(a), 1.0),
        "One second accumulated"
    )

    check(
        not policy.can_release(active),
        "One second is insufficient"
    )

    check(
        policy.update(registry, candidates, 1.5),
        "Accumulate additional time"
    )

    check(
        is_equal_approx(policy.get_elapsed(a), 2.5),
        "Two and a half seconds accumulated"
    )

    check(
        not policy.can_release(active),
        "Grace period not yet completed"
    )

    check(
        policy.update(registry, candidates, 0.5),
        "Complete grace period"
    )

    check(
        policy.can_release(active),
        "Active region eligible after three seconds"
    )

    check(
        policy.can_release(loaded),
        "Loaded region independently eligible"
    )

    check(
        policy.update(registry, candidates, 100.0),
        "Large finite delta accepted"
    )

    check(
        policy.get_elapsed(a) == 3.0,
        "Elapsed time capped at grace period"
    )

    # Returning demand cancels the previous timer.
    var only_loaded: Array[Vector2i] = [b]

    check(
        policy.update(registry, only_loaded, 0.2),
        "Returning demand removes active candidate"
    )

    check(
        policy.get_tracked_count() == 1,
        "Only remaining candidate tracked"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "Removed candidate timer reset"
    )

    check(
        not policy.can_release(active),
        "Returning region cannot release"
    )

    check(
        policy.can_release(loaded),
        "Independent candidate remains eligible"
    )

    check(
        policy.update(registry, candidates, 0.2),
        "Previously removed candidate returns"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "Returning candidate starts a new timer"
    )

    # Duplicate coordinates must not accelerate time.
    var duplicates: Array[Vector2i] = [a, a, a, b, b]

    check(
        policy.update(registry, duplicates, 1.0),
        "Duplicate candidates accepted"
    )

    check(
        is_equal_approx(policy.get_elapsed(a), 1.0),
        "Duplicate coordinates counted only once"
    )

    check(
        policy.get_tracked_count() == 2,
        "Duplicate coordinates do not create entries"
    )

    check(
        policy.update(registry, candidates, 2.0),
        "Complete renewed grace period"
    )

    check(
        policy.can_release(active),
        "Active candidate eligible again"
    )

    # Pins immediately prevent release.
    check(active.pin(&"mission"), "Protect active region")

    check(
        not policy.can_release(active),
        "Pin immediately prevents release"
    )

    check(
        policy.update(registry, candidates, 1.0),
        "Pinned candidate excluded during update"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "Pinned candidate history removed"
    )

    check(
        policy.get_tracked_count() == 1,
        "Only unpinned candidate remains"
    )

    check(active.unpin(&"mission"), "Release mission pin")

    check(
        policy.update(registry, candidates, 1.0),
        "Unpinned candidate tracked again"
    )

    check(
        not policy.can_release(active),
        "Unpinned candidate requires a new grace period"
    )

    check(
        policy.update(registry, candidates, 3.0),
        "Complete grace period after unpinning"
    )

    check(
        policy.can_release(active),
        "Unpinned candidate becomes eligible"
    )

    # A state change requires a separate grace period.
    check(
        active.transition_to(ChunkState.State.LOADED),
        "Deactivate active region"
    )

    check(
        not policy.can_release(active),
        "State change invalidates previous eligibility"
    )

    check(
        policy.update(registry, candidates, 3.0),
        "Track new loaded state"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "Loaded state starts a new timer"
    )

    check(
        not policy.can_release(active),
        "Loaded state cannot immediately unload"
    )

    check(
        policy.update(registry, candidates, 3.0),
        "Complete loaded-state grace period"
    )

    check(
        policy.can_release(active),
        "Loaded state becomes eligible"
    )

    # Ignore unavailable and transitional regions.
    var mixed: Array[Vector2i] = [
        a, b, c, d, e, missing
    ]

    check(
        policy.update(registry, mixed, 0.2),
        "Mixed candidates accepted"
    )

    check(
        policy.get_tracked_count() == 2,
        "Only active or loaded records tracked"
    )

    check(
        not policy.can_release(unloaded),
        "Unloaded region rejected"
    )

    check(
        not policy.can_release(loading),
        "Loading region rejected"
    )

    check(
        not policy.can_release(unloading),
        "Unloading region rejected"
    )

    check(
        policy.get_elapsed(missing) == 0.0,
        "Missing coordinate ignored"
    )

    # Replacing a record must invalidate old history.
    check(
        loaded.transition_to(ChunkState.State.UNLOADING),
        "Begin unloading old record"
    )

    check(
        loaded.transition_to(ChunkState.State.UNLOADED),
        "Complete unloading old record"
    )

    check(
        registry.unregister_chunk(b),
        "Remove old record"
    )

    var replacement := registry.register_chunk(b)
    prepare_loaded(replacement)

    check(
        replacement != loaded,
        "Replacement has a different identity"
    )

    check(
        not policy.can_release(replacement),
        "Replacement cannot inherit old eligibility"
    )

    check(
        policy.update(registry, candidates, 3.0),
        "Track replacement record"
    )

    check(
        policy.get_elapsed(b) == 0.0,
        "Replacement starts with a new timer"
    )

    check(
        not policy.can_release(replacement),
        "Replacement requires full grace period"
    )

    # Explicit history management.
    policy.forget(a)

    check(
        policy.get_tracked_count() == 1,
        "Forget removes only selected coordinate"
    )

    check(
        not policy.can_release(active),
        "Forgotten region cannot release"
    )

    policy.clear()

    check(
        policy.get_tracked_count() == 0,
        "Clear removes all history"
    )

    check(
        policy.update(registry, candidates, 0.0),
        "Zero delta accepted"
    )

    check(
        policy.update(registry, candidates, 0.0),
        "Repeated zero delta accepted"
    )

    check(
        policy.get_elapsed(a) == 0.0,
        "Zero delta does not advance timer"
    )

    check(
        policy.update(registry, empty, 1.0),
        "Empty candidate list accepted"
    )

    check(
        policy.get_tracked_count() == 0,
        "Empty candidate list clears history"
    )

    # Invalid inputs must fail safely.
    for invalid_delta in [-1.0, INF, NAN]:
        check(
            policy.update(registry, candidates, 0.0),
            "Prepare history before invalid delta"
        )

        check(
            not policy.update(
                registry, candidates, invalid_delta
            ),
            "Invalid delta rejected"
        )

        check(
            policy.get_tracked_count() == 0,
            "Invalid delta clears history"
        )

    check(
        not policy.update(null, candidates, 1.0),
        "Null registry rejected"
    )

    for invalid_period in [-1.0, INF, NAN]:
        policy.grace_period = invalid_period

        check(
            not policy.is_valid(),
            "Invalid grace period rejected"
        )

        check(
            not policy.update(registry, candidates, 1.0),
            "Invalid policy cannot update"
        )

        check(
            not policy.can_release(active),
            "Invalid policy cannot authorize release"
        )

    # Zero grace period explicitly disables temporal delay.
    policy.grace_period = 0.0

    check(policy.is_valid(), "Zero grace period is valid")

    check(
        policy.update(registry, candidates, 0.0),
        "Zero grace period update accepted"
    )

    check(
        policy.can_release(active),
        "Zero grace period allows immediate release"
    )

    check(
        policy.can_release(replacement),
        "Replacement eligible with zero grace period"
    )

    policy.clear()
    policy.grace_period = 3.0

    # Simulate different update frequencies.
    for interval in [0.125, 0.25, 0.5, 1.0]:
        policy.clear()

        check(
            policy.update(registry, candidates, 0.0),
            "Initialize frequency simulation"
        )

        var steps := roundi(3.0 / interval)

        for index in range(steps):
            check(
                not policy.can_release(active),
                "Release blocked before grace period"
            )

            check(
                policy.update(
                    registry, candidates, interval
                ),
                "Advance simulated time"
            )

        check(
            policy.can_release(active),
            "Release authorized after equivalent elapsed time"
        )

    check(
        registry.get_chunk_count() == 5,
        "Policy preserves registry size"
    )

    check(
        active.get_state() == ChunkState.State.LOADED,
        "Policy does not modify region state"
    )

    check(
        replacement.get_state() == ChunkState.State.LOADED,
        "Policy preserves replacement state"
    )

    policy.clear()

    print(
        "[StreamingRetentionPolicy] Passed: ",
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


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
