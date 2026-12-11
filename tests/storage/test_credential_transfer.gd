extends SceneTree

const CredentialTransfer = preload(
    "res://scripts/storage/credential_transfer.gd"
)

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

const CaptureOperation = preload(
    "res://scripts/hacking/capture_operation.gd"
)

const VirtualFilesystem = preload(
    "res://scripts/computer/core/virtual_filesystem.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var transfer := CredentialTransfer.new()
    var storage := DroneStorage.new()
    var operation := CaptureOperation.new()
    var filesystem := VirtualFilesystem.new()

    var result := transfer.transfer(
        storage, operation, filesystem, true, true
    )

    check(
        not result["success"],
        "Transfer without capture rejected"
    )

    operation.start(
        "corp-router-001",
        "CORP-NET-01",
        "capture_0001",
        1,
        true
    )

    operation.on_night_advanced(2, true, storage)

    var filename := operation.get_filename()
    var destination := "/home/player/Downloads/" + filename

    check(
        storage.has_file(filename),
        "Captured file exists in drone storage"
    )

    result = transfer.transfer(
        storage, operation, filesystem, false, true
    )

    check(
        not result["success"],
        "Unrecovered drone rejected"
    )

    result = transfer.transfer(
        storage, operation, filesystem, true, false
    )

    check(
        not result["success"],
        "Disconnected USB rejected"
    )

    check(
        not filesystem.exists(destination),
        "Rejected transfers create no files"
    )

    result = transfer.transfer(
        storage, operation, filesystem, true, true
    )

    check(
        result["success"],
        "Valid transfer succeeds"
    )

    check(
        filesystem.is_file(destination),
        "Destination file exists"
    )

    check(
        operation.validate_capture(
            filesystem.read_file(destination)
        ),
        "Transferred content is valid"
    )

    check(
        storage.has_file(filename),
        "Original file remains in drone"
    )

    result = transfer.transfer(
        storage, operation, filesystem, true, true
    )

    check(
        not result["success"],
        "Duplicate transfer rejected"
    )

    filesystem.remove_file(destination)
    storage.remove_file(filename)

    result = transfer.transfer(
        storage, operation, filesystem, true, true
    )

    check(
        not result["success"],
        "Missing source file rejected"
    )

    storage.write_file(filename, "invalid credential")

    result = transfer.transfer(
        storage, operation, filesystem, true, true
    )

    check(
        not result["success"],
        "Invalid credential rejected"
    )

    print("")
    print("===== CREDENTIAL TRANSFER TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
