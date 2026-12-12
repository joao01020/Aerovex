extends Node3D

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const StreamingObserver = preload(
    "res://scripts/world/streaming/streaming_observer.gd"
)

const ChunkCatalog = preload(
    "res://scripts/world/streaming/chunk_catalog.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

const ChunkSceneBuilder = preload(
    "res://scripts/world/streaming/chunk_scene_builder.gd"
)

const StreamingManager = preload(
    "res://scripts/world/streaming/streaming_manager.gd"
)

const ChunkVisualHandoff = preload(
    "res://scripts/world/streaming/chunk_visual_handoff.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

@export var visual_handoff_enabled: bool = false
const StreamingPrediction = preload(
    "res://scripts/world/streaming/streaming_prediction.gd"
)

const ChunkHLODController = preload(
    "res://scripts/world/streaming/chunk_hlod_controller.gd"
)

@export var hlod_enabled: bool = false

var _hlod := ChunkHLODController.new()
var _hlod_distribution: Dictionary = {}

@export var unloading_enabled: bool = false
@export var prediction_enabled: bool = false
@export var update_interval: float = 0.2
@export var player_radius: int = 1
@export var drone_radius: int = 2

var _config: ChunkConfig
var _registry := ChunkRegistry.new()
var _observers := ObserverRegistry.new()
var _catalog := ChunkCatalog.new()
var _loader := ChunkLoader.new()
var _builder := ChunkSceneBuilder.new()
var _handoff := ChunkVisualHandoff.new()

var _manager: StreamingManager

var _player_observer := StreamingObserver.new(&"player")
var _drone_observer := StreamingObserver.new(&"drone")

var _city: Node3D
var _player: Node3D
var _drone: Node3D

var _prediction := StreamingPrediction.new()
var _previous_positions: Dictionary = {}

var _elapsed: float = 0.0
var _initialized: bool = false


func _ready() -> void:
    set_process(false)

    # Preserve the original city during integration validation.
    hide()


func initialize(
    city: Node3D,
    config: ChunkConfig,
    player: Node3D,
    drone: Node3D
) -> bool:
    if _initialized:
        return false

    if not is_inside_tree():
        return false

    if not is_instance_valid(city):
        return false

    if config == null or not config.is_valid():
        return false

    if not is_instance_valid(player):
        return false

    if not is_instance_valid(drone):
        return false

    if not drone.has_method("is_stored"):
        return false

    if not is_finite(update_interval) or update_interval <= 0.0:
        return false

    if player_radius < 0 or drone_radius < 0:
        return false

    var scenes := _builder.build_scenes(city, config)

    if scenes.is_empty():
        print("[CityStreaming] No regional scenes available")
        return false

    var registry := ChunkRegistry.new()
    var catalog := ChunkCatalog.new()
    var observers := ObserverRegistry.new()

    for coordinate in scenes:
        if not catalog.register_scene(
            coordinate,
            scenes[coordinate]
        ):
            return false

        registry.register_chunk(coordinate)

    _player_observer.radius = player_radius
    _drone_observer.radius = drone_radius

    if not observers.register_observer(_player_observer):
        return false

    if not observers.register_observer(_drone_observer):
        return false

    _city = city
    _config = config
    _player = player
    _drone = drone

    _registry = registry
    _catalog = catalog
    _observers = observers

    _manager = StreamingManager.new(
        _config,
        _registry,
        _observers,
        _catalog,
        _loader
    )

    _manager.unloading_enabled = unloading_enabled

    if unloading_enabled:
        print("[CityStreaming] Automatic unloading enabled")

    if prediction_enabled:
        print("[CityStreaming] Predictive loading enabled")

    if visual_handoff_enabled:
        if not _handoff.initialize(_city):
            print("[CityStreaming] Visual handoff initialization failed")
            return false

        show()

        print("[CityStreaming] Visual handoff enabled")

    if hlod_enabled:
        if not _hlod.initialize(_city):
            _hlod.shutdown()
            hlod_enabled = false
            print("[CityStreaming] HLOD unavailable")
        else:
            print("[CityStreaming] HLOD enabled")

    _initialized = true

    print(
        "[CityStreaming] Registered regions: ",
        _registry.get_chunk_count()
    )

    print(
        "[CityStreaming] Registered observers: ",
        _observers.get_observer_count()
    )

    if not visual_handoff_enabled:
        print("[CityStreaming] Validation mode initialized")

    _update_streaming()
    set_process(true)

    return true


func _process(delta: float) -> void:
    if not _initialized:
        return

    _elapsed += delta

    if _elapsed < update_interval:
        return

    var elapsed := _elapsed
    _elapsed = 0.0

    _update_streaming(elapsed)


func _update_observers() -> void:
    _player_observer.enabled = is_instance_valid(_player)

    if _player_observer.enabled:
        _player_observer.position = _city.to_local(
            _player.global_position
        )

    _drone_observer.enabled = is_instance_valid(_drone)

    if _drone_observer.enabled:
        _drone_observer.enabled = not bool(
            _drone.call("is_stored")
        )

    if _drone_observer.enabled:
        _drone_observer.position = _city.to_local(
            _drone.global_position
        )


func _update_streaming(delta: float = 0.0) -> void:
    if not is_instance_valid(_city):
        set_process(false)
        return

    _hlod.restore_all()

    if visual_handoff_enabled:
        _handoff.reconcile()

    _update_observers()

    _manager.unloading_enabled = unloading_enabled

    _manager.prediction_enabled = prediction_enabled
    _manager.predicted_chunks = _collect_predictions(delta)

    var report := _manager.update(self, delta)

    if not report["accepted"]:
        print(
            "[CityStreaming] Update rejected: ",
            report["reason"]
        )
        return

    if visual_handoff_enabled:
        _synchronize_visuals()

    if hlod_enabled:
        _update_hlod()

    if not report["loaded"].is_empty():
        print(
            "[CityStreaming] Loaded: ",
            report["loaded"]
        )

    if not report["preloaded"].is_empty():
        print(
            "[CityStreaming] Preloaded: ",
            report["preloaded"]
        )

    if not report["activated"].is_empty():
        print(
            "[CityStreaming] Activated: ",
            report["activated"]
        )

    if not report["deactivated"].is_empty():
        print(
            "[CityStreaming] Deactivated: ",
            report["deactivated"]
        )

    if not report["unloaded"].is_empty():
        print(
            "[CityStreaming] Unloaded: ",
            report["unloaded"]
        )

    if not report["deactivation_failed"].is_empty():
        print(
            "[CityStreaming] Deactivation failures: ",
            report["deactivation_failed"]
        )

    if not report["unload_failed"].is_empty():
        print(
            "[CityStreaming] Unload failures: ",
            report["unload_failed"]
        )

    if not report["load_failed"].is_empty():
        print(
            "[CityStreaming] Load failures: ",
            report["load_failed"]
        )

    if not report["activation_failed"].is_empty():
        print(
            "[CityStreaming] Activation failures: ",
            report["activation_failed"]
        )


func _synchronize_visuals() -> void:
    for record in _registry.get_chunks():
        var coordinate := record.get_coordinate()

        if record.get_state() != ChunkState.State.ACTIVE:
            _handoff.restore_region(coordinate)
            continue

        var instance := _loader.get_instance(coordinate)

        if not is_instance_valid(instance):
            _handoff.restore_region(coordinate)
            continue

        if _handoff.is_region_active(coordinate):
            continue

        instance.hide()

        if _handoff.activate_region(coordinate, instance):
            print("[CityStreaming] Visual handoff: ", coordinate)
        else:
            print("[CityStreaming] Visual handoff deferred: ", coordinate)


func _exit_tree() -> void:
    _hlod.shutdown()
    _handoff.restore_all()


func _update_hlod() -> void:
    var positions: Array[Vector3] = []

    if _player_observer.enabled:
        positions.append(_player_observer.position)

    if _drone_observer.enabled:
        positions.append(_drone_observer.position)

    var active_instances: Dictionary = {}

    if visual_handoff_enabled:
        for record in _registry.get_chunks():
            var coordinate := record.get_coordinate()

            if not _handoff.is_region_active(coordinate):
                continue

            var instance := _loader.get_instance(coordinate)

            if is_instance_valid(instance):
                active_instances[coordinate] = instance

    _hlod.update(positions, active_instances)

    var distribution := _hlod.get_level_distribution()

    if distribution != _hlod_distribution:
        _hlod_distribution = distribution
        print("[HLOD] Levels: ", distribution)


func get_transferred_chunk_count() -> int:
    return _handoff.get_active_region_count()


func is_initialized() -> bool:
    return _initialized


func get_registered_chunk_count() -> int:
    return _registry.get_chunk_count()


func get_loaded_chunk_count() -> int:
    return _loader.get_instance_count()


func get_state_distribution() -> Dictionary:
    return _registry.get_state_distribution()


func _collect_predictions(delta: float) -> Dictionary:
    var result: Dictionary = {}

    if not prediction_enabled:
        _previous_positions.clear()
        return result

    for observer in [_player_observer, _drone_observer]:
        var identifier: StringName = observer.get_identifier()

        if not observer.enabled or not observer.position.is_finite():
            _previous_positions.erase(identifier)
            continue

        var position: Vector3 = observer.position

        if (
            is_finite(delta)
            and delta > 0.0
            and _previous_positions.has(identifier)
        ):
            var previous: Vector3 = _previous_positions[identifier]
            var velocity := (position - previous) / delta

            # Reject large discontinuities such as teleportation.
            if velocity.is_finite() and velocity.length() <= 100.0:
                var coordinates := _prediction.get_predicted_chunks(
                    _config,
                    position,
                    velocity,
                    observer.radius
                )

                for coordinate in coordinates:
                    if _registry.has_chunk(coordinate):
                        result[coordinate] = true

        _previous_positions[identifier] = position

    var requirements := _observers.get_chunk_requirements(_config)

    for coordinate in requirements:
        result.erase(coordinate)

    return result
