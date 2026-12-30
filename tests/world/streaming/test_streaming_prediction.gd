extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const StreamingPrediction = preload(
    "res://scripts/world/streaming/streaming_prediction.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var config := ChunkConfig.new()
    var prediction := StreamingPrediction.new()
    var origin := Vector3.ZERO

    check(prediction.is_valid(), "Default configuration")

    check(
        prediction.predict_position(
            origin, Vector3.ZERO
        ) == origin,
        "Stationary observer"
    )

    check(
        prediction.predict_position(
            origin, Vector3(0.0, 20.0, 0.0)
        ) == origin,
        "Vertical movement ignored"
    )

    check(
        prediction.predict_position(
            origin, Vector3(0.1, 0.0, 0.0)
        ) == origin,
        "Minimum speed respected"
    )

    check(
        prediction.predict_position(
            origin, Vector3(5.0, 0.0, 0.0)
        ).is_equal_approx(Vector3(10.0, 0.0, 0.0)),
        "Prediction horizon respected"
    )

    check(
        prediction.predict_position(
            origin, Vector3(100.0, 0.0, 0.0)
        ).is_equal_approx(Vector3(36.0, 0.0, 0.0)),
        "Maximum distance respected"
    )

    check(
        prediction.predict_position(
            origin, Vector3(-100.0, 0.0, 0.0)
        ).is_equal_approx(Vector3(-36.0, 0.0, 0.0)),
        "Negative movement"
    )

    check(
        prediction.predict_position(
            origin, Vector3(INF, 0.0, 0.0)
        ) == origin,
        "Invalid velocity rejected"
    )

    var diagonal := prediction.predict_position(
        origin, Vector3(100.0, 0.0, 100.0)
    )

    check(
        is_equal_approx(diagonal.length(), 36.0),
        "Diagonal distance limited"
    )

    var directions: Array[Vector3] = [
        Vector3(100.0, 0.0, 0.0),
        Vector3(-100.0, 0.0, 0.0),
        Vector3(0.0, 0.0, 100.0),
        Vector3(0.0, 0.0, -100.0)
    ]

    for direction in directions:
        for radius in range(3):
            var chunks := prediction.get_predicted_chunks(
                config, origin, direction, radius
            )

            check(
                chunks.size() == radius * 2 + 1,
                "Expected directional region count"
            )

            var unique: Dictionary = {}

            for coordinate in chunks:
                check(
                    config.chunk_distance(
                        coordinate, Vector2i.ZERO
                    ) > radius,
                    "Current demand excluded"
                )

                check(
                    not unique.has(coordinate),
                    "No duplicate predictions"
                )

                unique[coordinate] = true

    check(
        prediction.get_predicted_chunks(
            config, origin, Vector3.ZERO, 2
        ).is_empty(),
        "Stationary observer creates no predictions"
    )

    check(
        prediction.get_predicted_chunks(
            config, origin, Vector3.ONE, -1
        ).is_empty(),
        "Invalid radius rejected"
    )

    check(
        prediction.get_predicted_chunks(
            null, origin, Vector3.ONE, 1
        ).is_empty(),
        "Missing configuration rejected"
    )

    prediction.prediction_seconds = -1.0

    check(
        not prediction.is_valid(),
        "Invalid prediction horizon rejected"
    )

    check(
        prediction.get_predicted_chunks(
            config, origin, Vector3.ONE, 1
        ).is_empty(),
        "Invalid prediction produces no demand"
    )

    print(
        "[StreamingPrediction] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
