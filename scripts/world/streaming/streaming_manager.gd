extends RefCounted

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const StreamingPlanner = preload(
    "res://scripts/world/streaming/streaming_planner.gd"
)

const ChunkCatalog = preload(
    "res://scripts/world/streaming/chunk_catalog.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

var _config: ChunkConfig
var _registry: ChunkRegistry
var _observers: ObserverRegistry
var _catalog: ChunkCatalog
var _loader: ChunkLoader

const StreamingRetryPolicy = preload(
    "res://scripts/world/streaming/streaming_retry_policy.gd"
)

const StreamingRetentionPolicy = preload(
    "res://scripts/world/streaming/streaming_retention_policy.gd"
)

var _planner := StreamingPlanner.new()
var _retention := StreamingRetentionPolicy.new()

var _load_retry := StreamingRetryPolicy.new()
var _activation_retry := StreamingRetryPolicy.new()

var _update_index: int = 0

var _retry_records: Dictionary = {}

var _is_updating: bool = false

var max_loads_per_update: int = 2
var max_activations_per_update: int = 2

var prediction_enabled: bool = false
var predicted_chunks: Dictionary = {}
var max_preloads_per_update: int = 1

var unloading_enabled: bool = false
var retention_margin: int = 1
var max_deactivations_per_update: int = 1
var max_unloads_per_update: int = 1


func _init(
    config: ChunkConfig,
    registry: ChunkRegistry,
    observers: ObserverRegistry,
    catalog: ChunkCatalog,
    loader: ChunkLoader
) -> void:
    _config = config
    _registry = registry
    _observers = observers
    _catalog = catalog
    _loader = loader


func is_valid() -> bool:
    return (
        _config != null
        and _config.is_valid()
        and _registry != null
        and _observers != null
        and _catalog != null
        and _loader != null
        and max_preloads_per_update >= 0
        and max_loads_per_update >= 0
        and max_activations_per_update >= 0
        and max_deactivations_per_update >= 0
        and max_unloads_per_update >= 0
        and retention_margin >= 0
        and _retention.is_valid()
    )


func is_updating() -> bool:
    return _is_updating


func update(
    parent: Node3D,
    delta: float = 0.0
) -> Dictionary:
    var report := {
        "accepted": false,
        "reason": "",
        "load_attempts": 0,
        "activation_attempts": 0,
        "deactivation_attempts": 0,
        "unload_attempts": 0,
        "loaded": [],
        "preloaded": [],
        "activated": [],
        "deactivated": [],
        "unloaded": [],
        "load_failed": [],
        "activation_failed": [],
        "deactivation_failed": [],
        "unload_failed": [],
        "missing_scenes": [],
        "deferred_loads": [],
        "deferred_activations": [],
        "deferred_deactivations": [],
        "deferred_unloads": [],
        "retry_deferred_loads": [],
        "retry_deferred_activations": []
    }

    if _is_updating:
        report["reason"] = "update_in_progress"
        return report

    if not is_valid():
        _retention.clear()
        report["reason"] = "invalid_configuration"
        return report

    if not _is_valid_parent(parent):
        _retention.clear()
        report["reason"] = "invalid_parent"
        return report

    if not is_finite(delta) or delta < 0.0:
        _retention.clear()
        report["reason"] = "invalid_delta"
        return report

    _is_updating = true

    report["accepted"] = true

    _update_index += 1

    var load_budget := max_loads_per_update
    var activation_budget := max_activations_per_update
    var deactivation_budget := max_deactivations_per_update
    var unload_budget := max_unloads_per_update
    var release_enabled := unloading_enabled

    # Reconcile missing physical instances before planning.
    _loader.get_instance_count()

    _cleanup_retry_history()

    var plan := _planner.create_plan(
        _registry,
        _observers,
        _config,
        false,
        0,
        false,
        _get_predictions()
    )

    _execute_activations(
        plan,
        parent,
        activation_budget,
        report
    )

    _execute_loads(
        plan,
        load_budget,
        report
    )

    if (
        prediction_enabled
        and is_valid()
        and _is_valid_parent(parent)
    ):
        var remaining := maxi(
            0,
            load_budget - int(report["load_attempts"])
        )

        var preload_budget := mini(
            remaining,
            max_preloads_per_update
        )

        if preload_budget > 0:
            var prediction_plan := _planner.create_plan(
                _registry,
                _observers,
                _config,
                false,
                0,
                false,
                _get_predictions()
            )

            # Current demand always takes precedence.
            if prediction_plan["load"].is_empty():
                var loaded_before: int = report["loaded"].size()

                _execute_loads(
                    {"load": prediction_plan["preload"]},
                    int(report["load_attempts"]) + preload_budget,
                    report
                )

                for index in range(
                    loaded_before,
                    report["loaded"].size()
                ):
                    report["preloaded"].append(
                        report["loaded"][index]
                    )

    if (
        release_enabled
        and unloading_enabled
        and is_valid()
        and _is_valid_parent(parent)
    ):
        _update_unloading(
            parent,
            delta,
            deactivation_budget,
            unload_budget,
            report
        )
    else:
        _retention.clear()

    _is_updating = false

    return report


func _execute_activations(
    plan: Dictionary,
    parent: Node3D,
    budget: int,
    report: Dictionary
) -> void:
    for coordinate in plan["activate"]:
        if not _activation_retry.can_attempt(
            coordinate,
            _update_index
        ):
            report["retry_deferred_activations"].append(coordinate)
            continue

        if report["activation_attempts"] >= budget:
            report["deferred_activations"].append(coordinate)
            continue

        if not _is_valid_parent(parent):
            report["deferred_activations"].append(coordinate)
            continue

        var record := _registry.get_chunk(coordinate)

        if record == null:
            continue

        if record.get_state() != ChunkState.State.LOADED:
            continue

        report["activation_attempts"] += 1

        if _loader.activate_chunk(record, parent):
            _activation_retry.record_success(coordinate)
            _release_retry_record_if_unused(coordinate)
            report["activated"].append(coordinate)
        else:
            _activation_retry.record_failure(
                coordinate,
                _update_index
            )
            _retry_records[coordinate] = record
            report["activation_failed"].append(coordinate)


func _execute_loads(
    plan: Dictionary,
    budget: int,
    report: Dictionary
) -> void:
    for coordinate in plan["load"]:
        var record := _registry.get_chunk(coordinate)

        if record == null:
            continue

        if record.get_state() != ChunkState.State.UNLOADED:
            continue

        var scene := _catalog.get_scene(coordinate)

        if scene == null:
            report["missing_scenes"].append(coordinate)
            continue

        if not _load_retry.can_attempt(
            coordinate,
            _update_index
        ):
            report["retry_deferred_loads"].append(coordinate)
            continue

        if report["load_attempts"] >= budget:
            report["deferred_loads"].append(coordinate)
            continue

        report["load_attempts"] += 1

        if _loader.load_chunk(record, scene, _config):
            _load_retry.record_success(coordinate)
            _release_retry_record_if_unused(coordinate)
            report["loaded"].append(coordinate)
        else:
            _load_retry.record_failure(
                coordinate,
                _update_index
            )
            _retry_records[coordinate] = record
            report["load_failed"].append(coordinate)


func _update_unloading(
    parent: Node3D,
    delta: float,
    deactivation_budget: int,
    unload_budget: int,
    report: Dictionary
) -> void:
    var plan := _planner.create_plan(
        _registry,
        _observers,
        _config,
        true,
        retention_margin,
        false,
        _get_predictions()
    )

    var candidates: Array[Vector2i] = []

    candidates.append_array(plan["deactivate"])
    candidates.append_array(plan["unload"])

    if not _retention.update(
        _registry,
        candidates,
        delta
    ):
        return

    _execute_deactivations(
        parent,
        plan,
        deactivation_budget,
        report
    )

    _execute_unloads(
        parent,
        plan,
        unload_budget,
        report
    )

    # Reconcile retention after callbacks without advancing time.
    if (
        not unloading_enabled
        or not is_valid()
        or not _is_valid_parent(parent)
    ):
        _retention.clear()
        return

    var current_plan := _planner.create_plan(
        _registry,
        _observers,
        _config,
        true,
        retention_margin,
        false,
        _get_predictions()
    )

    candidates.clear()
    candidates.append_array(current_plan["deactivate"])
    candidates.append_array(current_plan["unload"])

    _retention.update(_registry, candidates, 0.0)


func _execute_deactivations(
    parent: Node3D,
    plan: Dictionary,
    budget: int,
    report: Dictionary
) -> void:
    for coordinate in plan["deactivate"]:
        if not unloading_enabled:
            return

        if not _is_valid_parent(parent):
            _retention.clear()
            return

        var record := _registry.get_chunk(coordinate)

        if record == null:
            continue

        if record.get_state() != ChunkState.State.ACTIVE:
            continue

        if not _retention.can_release(record):
            continue

        if not _can_release_coordinate(
            coordinate,
            "deactivate"
        ):
            _retention.forget(coordinate)
            continue

        if report["deactivation_attempts"] >= budget:
            report["deferred_deactivations"].append(coordinate)
            continue

        report["deactivation_attempts"] += 1

        if _loader.deactivate_chunk(record):
            _retention.forget(coordinate)
            report["deactivated"].append(coordinate)
        else:
            report["deactivation_failed"].append(coordinate)


func _execute_unloads(
    parent: Node3D,
    plan: Dictionary,
    budget: int,
    report: Dictionary
) -> void:
    for coordinate in plan["unload"]:
        if not unloading_enabled:
            return

        if not _is_valid_parent(parent):
            _retention.clear()
            return

        var record := _registry.get_chunk(coordinate)

        if record == null:
            continue

        if record.get_state() != ChunkState.State.LOADED:
            continue

        if not _retention.can_release(record):
            continue

        if not _can_release_coordinate(
            coordinate,
            "unload"
        ):
            _retention.forget(coordinate)
            continue

        if report["unload_attempts"] >= budget:
            report["deferred_unloads"].append(coordinate)
            continue

        report["unload_attempts"] += 1

        if _loader.unload_chunk(record):
            _retention.forget(coordinate)

            _load_retry.record_success(coordinate)
            _activation_retry.record_success(coordinate)
            _release_retry_record_if_unused(coordinate)

            report["unloaded"].append(coordinate)
        else:
            report["unload_failed"].append(coordinate)


func _can_release_coordinate(
    coordinate: Vector2i,
    operation: String
) -> bool:
    if not unloading_enabled or not is_valid():
        return false

    var current_plan := _planner.create_plan(
        _registry,
        _observers,
        _config,
        true,
        retention_margin,
        false,
        _get_predictions()
    )

    return coordinate in current_plan[operation]


func _cleanup_retry_history() -> void:
    for coordinate in _retry_records.keys():
        var current_record := _registry.get_chunk(coordinate)

        if current_record == _retry_records[coordinate]:
            continue

        _load_retry.record_success(coordinate)
        _activation_retry.record_success(coordinate)

        _retry_records.erase(coordinate)


func _release_retry_record_if_unused(
    coordinate: Vector2i
) -> void:
    if _load_retry.get_failure_count(coordinate) > 0:
        return

    if _activation_retry.get_failure_count(coordinate) > 0:
        return

    _retry_records.erase(coordinate)


func _is_valid_parent(parent: Node3D) -> bool:
    if not is_instance_valid(parent):
        return false

    return (
        parent.is_inside_tree()
        and not parent.is_queued_for_deletion()
    )


func _get_predictions() -> Dictionary:
    if not prediction_enabled:
        return {}

    return predicted_chunks
