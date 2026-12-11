extends SceneTree

const MessageService = preload(
    "res://scripts/computer/messaging/message_service.gd"
)

const IncidentMessage = preload(
    "res://scripts/missions/messages/security_incident_message.gd"
)

const WebRuntime = preload(
    "res://scripts/network/web/web_runtime.gd"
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
    var service := MessageService.new()
    var runtime := WebRuntime.new()

    check(runtime.initialize(), "Virtual web initialized")

    check(
        service.get_all_messages().is_empty(),
        "Inbox starts empty"
    )

    check(
        service.get_unread_count() == 0,
        "Initial unread count is zero"
    )

    check(
        not service.receive_message({}),
        "Empty message rejected"
    )

    check(
        not service.receive_message({"id": "invalid"}),
        "Incomplete message rejected"
    )

    var message := IncidentMessage.create("1")
    var id: String = message["id"]

    check(
        service.receive_message(message),
        "Incident message received"
    )

    check(
        service.get_unread_count() == 1,
        "Unread count increased"
    )

    check(
        not service.receive_message(message),
        "Duplicate message rejected"
    )

    check(
        service.get_all_messages().size() == 1,
        "Only one message stored"
    )

    var stored := service.get_message(id)

    check(
        stored["sender"] == "Anônimo",
        "Correct contractor"
    )

    check(
        stored["subject"] == "Operação comprometida",
        "Correct message subject"
    )

    check(
        stored.get("username", "") == "admin",
        "Structured username preserved"
    )

    check(
        not stored["body"].contains("admin"),
        "Username separated from message body"
    )

    check(
        stored["body"].contains("Brute"),
        "Brute instruction included"
    )

    check(
        runtime.registry.has_server(stored["link"]),
        "Link resolves to registered virtual server"
    )

    check(
        not stored["read"],
        "Received message starts unread"
    )

    stored["body"] = "Modified"

    check(
        service.get_message(id)["body"] != "Modified",
        "Stored message protected from external modification"
    )

    check(
        service.mark_as_read(id),
        "Message marked as read"
    )

    check(
        service.get_unread_count() == 0,
        "Unread count cleared"
    )

    check(
        service.get_message(id)["read"],
        "Read state preserved"
    )

    check(
        not service.mark_as_read(id),
        "Repeated read rejected"
    )

    check(
        not service.mark_as_read("unknown"),
        "Unknown message rejected"
    )

    check(
        service.receive_message(IncidentMessage.create("2")),
        "New incident message accepted"
    )

    check(
        service.get_all_messages().size() == 2,
        "Previous messages preserved"
    )

    check(
        service.get_unread_count() == 1,
        "New incident remains unread"
    )

    print("\n===== MESSAGE SERVICE SUMMARY =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
