extends RefCounted

signal changed
signal message_received(id: String)

var _messages: Dictionary = {}


func receive_message(message: Dictionary) -> bool:
    var id: String = str(message.get("id", "")).strip_edges()

    if id.is_empty() or _messages.has(id):
        return false

    for field in ["sender", "subject", "body"]:
        if str(message.get(field, "")).strip_edges().is_empty():
            return false

    var entry := message.duplicate(true)

    entry["id"] = id
    entry["read"] = false

    _messages[id] = entry

    message_received.emit(id)
    changed.emit()

    return true


func get_message(id: String) -> Dictionary:
    if not _messages.has(id):
        return {}

    return _messages[id].duplicate(true)


func get_all_messages() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for id in _messages:
        result.append(get_message(id))

    return result


func get_unread_count() -> int:
    var count: int = 0

    for message in _messages.values():
        if not message["read"]:
            count += 1

    return count


func mark_as_read(id: String) -> bool:
    if not _messages.has(id):
        return false

    if _messages[id]["read"]:
        return false

    _messages[id]["read"] = true

    changed.emit()

    return true
