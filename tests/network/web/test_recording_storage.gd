extends SceneTree

const RecordingStorage = preload(
    "res://scripts/network/web/recording_storage.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func _initialize() -> void:
    var storage := RecordingStorage.new()

    check(
        storage.get_recording_count() == 0,
        "Initial storage is empty"
    )

    check(
        storage.create_motion_recording("").is_empty(),
        "Empty camera identifier rejected"
    )

    var first := storage.create_motion_recording("camera-002")
    var second := storage.create_motion_recording("camera-003")

    var first_id := str(first["id"])
    var second_id := str(second["id"])

    check(
        not first.is_empty(),
        "Motion recording created"
    )

    check(
        first["camera_id"] == "camera-002",
        "Recording associated with correct camera"
    )

    check(
        first["filename"] == "motion_0001.mp4",
        "Recording filename generated"
    )

    check(
        first_id != second_id,
        "Unique recording identifiers"
    )

    check(
        storage.get_recording_count() == 2,
        "Recording count correct"
    )

    check(
        storage.get_recordings("camera-002").size() == 1,
        "Camera recordings isolated"
    )

    check(
        storage.get_recordings("camera-001").is_empty(),
        "Camera without recordings remains empty"
    )

    check(
        storage.has_recording(first_id),
        "Recording exists"
    )

    check(
        storage.get_recording(first_id) == first,
        "Recording retrieved correctly"
    )

    first["filename"] = "modified.mp4"

    check(
        storage.get_recording(first_id)["filename"]
            == "motion_0001.mp4",
        "Stored recording protected from external changes"
    )

    check(
        not storage.remove_recording(
            "camera-003", first_id
        ),
        "Deletion from incorrect camera rejected"
    )

    check(
        storage.has_recording(first_id),
        "Recording preserved after invalid deletion"
    )

    check(
        storage.remove_recording(
            "camera-002", first_id
        ),
        "Correct recording removed"
    )

    check(
        not storage.has_recording(first_id),
        "Removed recording no longer exists"
    )

    check(
        storage.has_recording(second_id),
        "Other camera recording preserved"
    )

    check(
        not storage.remove_recording(
            "camera-002", first_id
        ),
        "Repeated deletion rejected"
    )

    check(
        storage.get_recording(first_id).is_empty(),
        "Removed recording cannot be retrieved"
    )

    check(
        storage.get_recording_count() == 1,
        "Storage count updated after deletion"
    )

    print("\n===== RECORDING STORAGE SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
