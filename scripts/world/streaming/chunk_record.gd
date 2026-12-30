extends RefCounted

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

signal state_changed(
    coordinate: Vector2i,
    previous: int,
    current: int
)

var _coordinate: Vector2i
var _state: int = ChunkState.State.UNLOADED
var _is_transitioning: bool = false
var _transition_token: RefCounted = null

var _pins: Dictionary = {}


func _init(coordinate: Vector2i = Vector2i.ZERO) -> void:
    _coordinate = coordinate


func get_coordinate() -> Vector2i:
    return _coordinate


func get_state() -> int:
    return _state


func acquire_transition_lock() -> RefCounted:
    if _is_transitioning or _transition_token != null:
        return null

    _transition_token = RefCounted.new()

    return _transition_token


func release_transition_lock(token: RefCounted) -> bool:
    if _is_transitioning:
        return false

    if token == null or token != _transition_token:
        return false

    _transition_token = null

    return true


func transition_to(
    target: int,
    token: RefCounted = null
) -> bool:
    if _is_transitioning:
        return false

    if token != _transition_token:
        return false

    if not ChunkState.is_valid_transition(_state, target):
        return false

    if target == ChunkState.State.UNLOADING and is_pinned():
        return false

    _is_transitioning = true

    var previous := _state
    _state = target

    state_changed.emit(
        _coordinate,
        previous,
        _state
    )

    _is_transitioning = false

    return true


func recover_missing_instance(token: RefCounted) -> bool:
    if _is_transitioning:
        return false

    if token == null or token != _transition_token:
        return false

    if (
        _state != ChunkState.State.LOADED
        and _state != ChunkState.State.ACTIVE
    ):
        return false

    _is_transitioning = true

    var previous := _state
    _state = ChunkState.State.UNLOADED

    state_changed.emit(
        _coordinate,
        previous,
        _state
    )

    _is_transitioning = false

    return true


func pin(owner: StringName) -> bool:
    if owner == &"" or _pins.has(owner):
        return false

    if _state == ChunkState.State.UNLOADING:
        return false

    _pins[owner] = true
    return true


func unpin(owner: StringName) -> bool:
    return _pins.erase(owner)


func is_pinned() -> bool:
    return not _pins.is_empty()


func get_pin_count() -> int:
    return _pins.size()
