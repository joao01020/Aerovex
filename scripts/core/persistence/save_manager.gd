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

signal save_completed
signal save_failed(reason: String)

var storage: Storage
var _busy := false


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
    if _busy:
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
