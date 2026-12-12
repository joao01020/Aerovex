extends SceneTree

const StreamingRetryPolicy = preload(
    "res://scripts/world/streaming/streaming_retry_policy.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var policy := StreamingRetryPolicy.new()

    var a := Vector2i.ZERO
    var b := Vector2i(2, -3)

    check(
        policy.get_tracked_count() == 0,
        "Policy initially empty"
    )

    check(
        policy.can_attempt(a, 0),
        "Unknown coordinate can attempt"
    )

    check(
        not policy.can_attempt(a, -1),
        "Negative update rejected"
    )

    check(
        not policy.record_failure(a, -1),
        "Invalid failure rejected"
    )

    check(
        policy.get_failure_count(a) == 0,
        "Invalid failure does not mutate policy"
    )

    var current_update: int = 0

    var delays: Array[int] = [
        1, 2, 4, 8, 16, 32, 32, 32
    ]

    for index in range(delays.size()):
        var delay := delays[index]

        check(
            policy.can_attempt(a, current_update),
            "Attempt allowed at update %d" % current_update
        )

        check(
            policy.record_failure(a, current_update),
            "Failure %d registered" % (index + 1)
        )

        check(
            policy.get_failure_count(a) == mini(index + 1, 6),
            "Failure count correct"
        )

        check(
            policy.get_next_update(a) == current_update + delay + 1,
            "Retry delay correct"
        )

        check(
            not policy.can_attempt(a, current_update),
            "Repeated attempt blocked"
        )

        check(
            not policy.record_failure(a, current_update),
            "Repeated failure registration rejected"
        )

        for offset in range(1, delay + 1):
            check(
                not policy.can_attempt(a, current_update + offset),
                "Cooldown update blocked"
            )

        check(
            policy.can_attempt(a, current_update + delay + 1),
            "Retry allowed after cooldown"
        )

        check(
            policy.can_attempt(b, current_update),
            "Independent coordinate unaffected"
        )

        current_update += delay + 1

    check(
        policy.get_tracked_count() == 1,
        "Only failed coordinate tracked"
    )

    check(
        policy.record_failure(b, current_update),
        "Independent failure registered"
    )

    check(
        policy.get_tracked_count() == 2,
        "Two independent failures tracked"
    )

    policy.record_success(a)

    check(
        policy.get_failure_count(a) == 0,
        "Success resets failure count"
    )

    check(
        policy.get_next_update(a) == 0,
        "Success resets retry delay"
    )

    check(
        policy.can_attempt(a, current_update),
        "Successful coordinate immediately eligible"
    )

    check(
        policy.get_failure_count(b) == 1,
        "Independent failure preserved"
    )

    check(
        policy.record_failure(a, current_update),
        "Failure after success registered"
    )

    check(
        policy.get_failure_count(a) == 1,
        "Backoff restarts after success"
    )

    check(
        policy.get_next_update(a) == current_update + 2,
        "Initial retry delay restored"
    )

    policy.clear()

    check(
        policy.get_tracked_count() == 0,
        "Clear removes all tracked failures"
    )

    check(
        policy.can_attempt(a, current_update),
        "First coordinate eligible after clear"
    )

    check(
        policy.can_attempt(b, current_update),
        "Second coordinate eligible after clear"
    )

    print(
        "[StreamingRetryPolicy] Passed: ",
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
