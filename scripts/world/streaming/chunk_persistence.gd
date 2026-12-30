extends RefCounted

const ChunkStateStore = preload(
    "res://scripts/world/streaming/chunk_state_store.gd"
)

var _store := ChunkStateStore.new()


func get_store() -> ChunkStateStore:
    return _store


func _collect_entities(
    node: Node,
    entities: Dictionary
) -> bool:
    if not is_instance_valid(node):
        return false

    if node.is_queued_for_deletion():
        return false

    var has_id := node.has_method("get_persistence_id")
    var has_capture := node.has_method("capture_persistent_state")
    var has_restore := node.has_method("restore_persistent_state")

    if has_id or has_capture or has_restore:
        if not (has_id and has_capture and has_restore):
            return false

        var raw_id = node.call("get_persistence_id")

        if not (raw_id is String or raw_id is StringName):
            return false

        var identifier := StringName(raw_id)

        if String(identifier).strip_edges().is_empty():
            return false

        if entities.has(identifier):
            return false

        entities[identifier] = node

    for child in node.get_children():
        if not _collect_entities(child, entities):
            return false

    return true


func capture(
    coordinate: Vector2i,
    chunk: Node3D
) -> bool:
    var entities: Dictionary = {}

    if not _collect_entities(chunk, entities):
        return false

    var staged := ChunkStateStore.new()

    for identifier in entities:
        var entity = entities[identifier]

        if not is_instance_valid(entity):
            return false

        var state = entity.call("capture_persistent_state")

        if not state is Dictionary:
            return false

        if not staged.save_entity(
            coordinate,
            identifier,
            state
        ):
            return false

    var snapshot := staged.get_region(coordinate)

    for identifier in snapshot:
        _store.save_entity(
            coordinate,
            identifier,
            snapshot[identifier]
        )

    return true


func restore(
    coordinate: Vector2i,
    chunk: Node3D
) -> bool:
    var entities: Dictionary = {}

    if not _collect_entities(chunk, entities):
        return false

    for identifier in entities:
        if not _store.has_entity(coordinate, identifier):
            continue

        var entity = entities[identifier]

        if not is_instance_valid(entity):
            return false

        var state := _store.get_entity(
            coordinate,
            identifier
        )

        var restored = entity.call(
            "restore_persistent_state",
            state
        )

        if not (restored is bool and restored):
            return false

    return true
