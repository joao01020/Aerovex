extends RefCounted

signal results_updated

const UPDATE_INTERVAL: float = 0.25

var active: bool = false
var elapsed: float = 0.0

var _results: Array[Dictionary] = []


func start() -> void:
    active = true
    elapsed = UPDATE_INTERVAL


func stop() -> void:
    active = false
    elapsed = 0.0
    _results.clear()

    results_updated.emit()


func update(
    delta: float,
    observer_position: Vector3,
    service: Node
) -> bool:
    if not active:
        return false

    if not is_instance_valid(service):
        return false

    if not is_finite(delta) or delta < 0.0:
        return false

    elapsed += delta

    if elapsed < UPDATE_INTERVAL:
        return false

    elapsed = 0.0

    _results = service.scan_networks(
        observer_position
    )

    results_updated.emit()

    return true


func get_results() -> Array[Dictionary]:
    return _results.duplicate(true)


func get_network_count() -> int:
    return _results.size()
