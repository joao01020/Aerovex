extends SceneTree

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

const CredentialFile = preload(
    "res://scripts/hacking/credential_file.gd"
)

var passed: int = 0
var failed: int = 0
var events: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var credential := CredentialFile.new(
        "corp-router-001",
        "CORP-NET-01",
        "capture_001",
        2
    )

    check(
        credential.is_valid(),
        "Valid virtual credential"
    )

    check(
        credential.get_filename() == "corp-net-01.cred",
        "Correct credential filename"
    )

    var information := credential.get_information()

    check(
        information["network_id"] == "corp-router-001",
        "Correct network identifier"
    )

    check(
        information["capture_night"] == 2,
        "Correct capture night"
    )

    check(
        information["simulated"] == true,
        "Credential explicitly simulated"
    )

    check(
        str(information["credential"]).begins_with("SIM-"),
        "Virtual credential prefix"
    )

    check(
        information["source"] == "JohnHacked",
        "Correct capture source"
    )

    var content := credential.serialize()

    check(
        not content.is_empty(),
        "Credential serialization"
    )

    var parsed = JSON.parse_string(content)

    check(
        parsed is Dictionary,
        "Valid JSON file"
    )

    check(
        credential.get_size() == content.to_utf8_buffer().size(),
        "Correct credential size"
    )

    check(
        credential.matches_content(content),
        "Original content validation"
    )

    check(
        not credential.matches_content(content + "modified"),
        "Reject modified credential"
    )

    var invalid := CredentialFile.new(
        "", "TEST", "capture_002", 2
    )

    check(
        not invalid.is_valid(),
        "Reject empty network identifier"
    )

    check(
        invalid.serialize().is_empty(),
        "Reject invalid serialization"
    )

    var premature := CredentialFile.new(
        "router", "TEST", "capture_003", 1
    )

    check(
        not premature.is_valid(),
        "Reject first-night capture"
    )

    var storage := DroneStorage.new()

    storage.storage_changed.connect(
        func() -> void:
            events += 1
    )

    check(
        storage.get_capacity() == 16 * 1024 * 1024,
        "Default storage capacity"
    )

    check(
        storage.get_file_count() == 0,
        "Initially empty storage"
    )

    check(
        storage.get_used_space() == 0,
        "Initially zero used space"
    )

    check(
        storage.write_file(
            credential.get_filename(),
            content
        ),
        "Store captured credential"
    )

    check(
        storage.get_file_count() == 1,
        "File count updated"
    )

    check(
        events == 1,
        "Storage event emitted"
    )

    check(
        storage.has_file(credential.get_filename()),
        "Credential exists"
    )

    check(
        storage.get_used_space() == credential.get_size(),
        "Used space updated"
    )

    check(
        storage.get_available_space()
            == storage.get_capacity() - credential.get_size(),
        "Available space updated"
    )

    var recovered := storage.read_file(
        credential.get_filename()
    )

    check(
        recovered["success"],
        "Read stored credential"
    )

    check(
        credential.matches_content(recovered["content"]),
        "Stored credential preserved"
    )

    check(
        not storage.write_file(
            credential.get_filename(),
            "modified"
        ),
        "Reject duplicate filename"
    )

    check(
        not storage.write_file("../test.cred", content),
        "Reject directory traversal"
    )

    check(
        not storage.write_file("folder/test.cred", content),
        "Reject nested path"
    )

    check(
        not storage.write_file("", content),
        "Reject empty filename"
    )

    check(
        not storage.write_file("empty.cred", ""),
        "Reject empty content"
    )

    check(
        not storage.read_file("unknown.cred")["success"],
        "Reject missing file"
    )

    check(
        storage.get_files() == ["corp-net-01.cred"],
        "List stored files"
    )

    var small_storage := DroneStorage.new(4)

    check(
        not small_storage.write_file("test.txt", "12345"),
        "Reject capacity overflow"
    )

    check(
        small_storage.write_file("test.txt", "1234"),
        "Accept exact capacity"
    )

    check(
        small_storage.get_available_space() == 0,
        "Storage full"
    )

    check(
        not small_storage.write_file("extra.txt", "1"),
        "Reject write to full storage"
    )

    check(
        storage.remove_file(credential.get_filename()),
        "Remove credential"
    )

    check(
        storage.get_used_space() == 0,
        "Storage space recovered"
    )

    check(
        not storage.remove_file("unknown.cred"),
        "Reject unknown removal"
    )

    check(
        events == 2,
        "Correct storage event count"
    )

    small_storage.clear()

    check(
        small_storage.get_file_count() == 0,
        "Clear storage"
    )

    check(
        small_storage.get_available_space() == 4,
        "Capacity restored"
    )

    print("")
    print("===== DRONE STORAGE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
