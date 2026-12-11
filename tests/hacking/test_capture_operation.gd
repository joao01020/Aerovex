extends SceneTree

const CaptureOperation = preload(
    "res://scripts/hacking/capture_operation.gd"
)

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

var passed: int = 0
var failed: int = 0
var captures: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func start_operation(
    operation: CaptureOperation,
    night: int = 1,
    valid: bool = true
) -> bool:
    return operation.start(
        "corp-router-001",
        "CORP-NET-01",
        "capture_001",
        night,
        valid
    )


func run_tests() -> void:
    var operation := CaptureOperation.new()
    var storage := DroneStorage.new()

    operation.credential_captured.connect(
        func(_filename: String) -> void:
            captures += 1
    )

    check(
        operation.state == CaptureOperation.State.IDLE,
        "Initially idle"
    )

    check(
        not operation.has_capture(),
        "Initially no credential"
    )

    check(
        not start_operation(operation, 1, false),
        "Reject invalid monitoring conditions"
    )

    check(
        not start_operation(operation, 0),
        "Reject invalid night"
    )

    check(
        start_operation(operation),
        "Start monitoring on first night"
    )

    check(
        operation.is_monitoring(),
        "Monitoring state active"
    )

    check(
        not start_operation(operation),
        "Reject duplicate operation"
    )

    check(
        not operation.reset(),
        "Reject reset during monitoring"
    )

    check(
        operation.update_conditions(true),
        "Preserve valid operation"
    )

    check(
        not operation.on_night_advanced(
            1, true, storage
        ),
        "Reject capture during first night"
    )

    check(
        storage.get_file_count() == 0,
        "No premature file creation"
    )

    check(
        operation.is_monitoring(),
        "Continue monitoring during first night"
    )

    check(
        operation.on_night_advanced(
            2, true, storage
        ),
        "Capture on second night"
    )

    check(
        operation.has_capture(),
        "Captured state active"
    )

    check(
        not operation.is_monitoring(),
        "Monitoring completed"
    )

    check(
        storage.get_file_count() == 1,
        "Exactly one captured file"
    )

    check(
        operation.get_filename() == "corp-net-01.cred",
        "Correct captured filename"
    )

    check(
        captures == 1,
        "Capture event emitted once"
    )

    var file := storage.read_file(
        operation.get_filename()
    )

    check(
        file["success"],
        "Captured file readable"
    )

    check(
        operation.validate_capture(file["content"]),
        "Captured content validated"
    )

    check(
        not operation.validate_capture("modified"),
        "Reject modified content"
    )

    check(
        operation.get_information()["capture_night"] == 2,
        "Correct capture night"
    )

    check(
        not operation.on_night_advanced(
            3, true, storage
        ),
        "Reject repeated capture"
    )

    check(
        captures == 1,
        "No duplicate capture event"
    )

    check(
        not operation.reset(),
        "Protect completed capture"
    )

    var interrupted := CaptureOperation.new()
    var empty_storage := DroneStorage.new()

    check(
        start_operation(interrupted),
        "Start independent operation"
    )

    check(
        not interrupted.update_conditions(false),
        "Detect lost monitoring conditions"
    )

    check(
        interrupted.state
            == CaptureOperation.State.INTERRUPTED,
        "Operation interrupted"
    )

    check(
        not interrupted.on_night_advanced(
            2, true, empty_storage
        ),
        "Reject capture after interruption"
    )

    check(
        empty_storage.get_file_count() == 0,
        "Interrupted operation creates no file"
    )

    check(
        interrupted.reset(),
        "Reset interrupted operation"
    )

    check(
        start_operation(interrupted, 4),
        "Restart on a later night"
    )

    check(
        not interrupted.on_night_advanced(
            4, true, empty_storage
        ),
        "Reject same-night capture after restart"
    )

    check(
        interrupted.on_night_advanced(
            5, true, empty_storage
        ),
        "Capture on following night after restart"
    )

    var full := CaptureOperation.new()
    var small_storage := DroneStorage.new(1)

    check(
        start_operation(full),
        "Start storage failure scenario"
    )

    check(
        not full.on_night_advanced(
            2, true, small_storage
        ),
        "Reject capture without storage space"
    )

    check(
        full.state == CaptureOperation.State.INTERRUPTED,
        "Storage failure interrupts operation"
    )

    check(
        full.get_information()["failure_reason"]
            == "storage_write_failed",
        "Correct storage failure reason"
    )

    check(
        small_storage.get_file_count() == 0,
        "No partial file after failure"
    )

    var cancelled := CaptureOperation.new()

    check(
        start_operation(cancelled),
        "Start cancellation scenario"
    )

    check(
        cancelled.interrupt(),
        "Cancel monitoring"
    )

    check(
        not cancelled.interrupt(),
        "Reject repeated cancellation"
    )

    check(
        cancelled.get_information()["failure_reason"]
            == "cancelled",
        "Correct cancellation reason"
    )

    var invalid := CaptureOperation.new()

    check(
        start_operation(invalid),
        "Start final condition scenario"
    )

    check(
        not invalid.on_night_advanced(
            2, false, DroneStorage.new()
        ),
        "Reject invalid conditions at night transition"
    )

    check(
        not invalid.has_capture(),
        "No capture with invalid conditions"
    )

    print("")
    print("===== CAPTURE OPERATION TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
