extends Node

const Schema = preload(
    "res://scripts/core/persistence/save_schema.gd"
)

const Storage = preload(
    "res://scripts/core/persistence/save_storage.gd"
)

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const Registry = preload(
    "res://scripts/core/persistence/save_registry.gd"
)

signal load_completed
signal load_failed(reason: String)

signal save_completed
signal save_failed(reason: String)

var storage: Storage
var _busy := false

var registry := Registry.new()
var last_error := ""
var restoration_compromised := false


func _init() -> void:
    storage = Storage.new()


func configure_directory(path: String) -> bool:
    if _busy or path.strip_edges().is_empty():
        return false

    storage = Storage.new(path)
    return true


func is_busy() -> bool:
    return _busy


func has_valid_save() -> bool:
    return storage.has_valid_save()


func save_snapshot(systems: Dictionary) -> bool:
    if _busy or restoration_compromised:
        return false

    _busy = true

    if not Validator.is_supported(systems):
        save_failed.emit("Unsupported systems")
        _busy = false
        return false

    var snapshot := Schema.create_snapshot(systems)
    var saved := storage.write_snapshot(snapshot)

    if saved:
        save_completed.emit()
    else:
        save_failed.emit(storage.last_error)

    _busy = false

    return saved


func load_snapshot() -> Dictionary:
    if _busy:
        return {}

    return storage.load_snapshot()


func register_system(
    id: String,
    target: Object,
    priority: int = 100
) -> bool:
    if _busy or restoration_compromised:
        return false

    return registry.register_system(
        id, target, priority
    )


func unregister_system(id: String) -> bool:
    if _busy or restoration_compromised:
        return false

    return registry.unregister_system(id)


func get_registered_system_count() -> int:
    return registry.get_system_count()


func save_game() -> bool:
    if _busy or restoration_compromised:
        return false

    _busy = true
    last_error = ""

    if registry.get_system_count() == 0:
        return finish_save_failure(
            "No registered systems"
        )

    var exported := registry.export_states()

    if not exported["ok"]:
        return finish_save_failure(
            str(exported.get("error", "Export failed"))
        )

    var systems: Dictionary = exported["systems"]

    var snapshot := Schema.create_snapshot(systems)

    if not storage.write_snapshot(snapshot):
        return finish_save_failure(storage.last_error)

    save_completed.emit()
    _busy = false

    return true


func finish_save_failure(reason: String) -> bool:
    last_error = reason
    save_failed.emit(reason)
    _busy = false

    return false


func load_game() -> bool:
    if _busy or restoration_compromised:
        return false

    _busy = true
    last_error = ""

    if registry.get_system_count() == 0:
        return finish_load_failure(
            "No registered systems"
        )

    var snapshot := storage.load_snapshot()

    if snapshot.is_empty():
        return finish_load_failure(storage.last_error)

    var systems: Dictionary = snapshot["systems"]

    if not registry.restore_states(systems):
        restoration_compromised = registry.rollback_failed

        return finish_load_failure(
            registry.last_error
        )

    load_completed.emit()
    _busy = false

    return true


func finish_load_failure(reason: String) -> bool:
    last_error = reason
    load_failed.emit(reason)
    _busy = false

    return false
