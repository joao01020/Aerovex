extends Node

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

const CameraDetector = preload(
    "res://scripts/surveillance/camera_detector.gd"
)

const DetectionState = preload(
    "res://scripts/surveillance/detection_state.gd"
)

const DRONE_DETECTION_TIME: float = 1.5
const PLAYER_DETECTION_TIME: float = 3.0


signal surveillance_changed(value: bool)
signal camera_registered(camera_id: String)
signal camera_removed(camera_id: String)
signal drone_detected(camera_id: String)
signal player_detected(camera_id: String)

var _enabled: bool = false
var _cameras: Dictionary = {}
var _detection_confirmed: bool = false
var _player_detected: bool = false


func register_camera(
    camera: SecurityCamera,
    max_altitude: float,
    spatial_detection: bool = false
) -> bool:
    if not is_instance_valid(camera):
        return false

    if not camera.is_node_ready():
        return false

    if not is_instance_valid(camera.optical_origin):
        return false

    var camera_id := camera.device_id

    if camera_id.strip_edges().is_empty():
        return false

    if _cameras.has(camera_id):
        return false

    if not is_finite(max_altitude) or max_altitude < 0.0:
        return false

    for entry in _cameras.values():
        if entry["camera"] == camera:
            return false

    var detection := DetectionState.new(DRONE_DETECTION_TIME)

    _cameras[camera_id] = {
        "camera": camera,
        "max_altitude": max_altitude,
        "spatial_detection": spatial_detection,
        "detection": detection,
        "player_detection": DetectionState.new(PLAYER_DETECTION_TIME)
    }

    camera_registered.emit(camera_id)

    return true


func unregister_camera(camera_id: String) -> bool:
    if not _cameras.has(camera_id):
        return false

    _cameras.erase(camera_id)

    camera_removed.emit(camera_id)

    return true


func get_camera_count() -> int:
    return _cameras.size()


func get_camera_ids() -> PackedStringArray:
    var ids := PackedStringArray()

    for camera_id in _cameras:
        ids.append(camera_id)

    ids.sort()

    return ids


func set_enabled(value: bool) -> void:
    if _enabled == value:
        return

    _enabled = value

    if not _enabled and not _detection_confirmed:
        reset_exposure()

    surveillance_changed.emit(value)


func is_enabled() -> bool:
    return _enabled


func is_drone_detected() -> bool:
    return _detection_confirmed


func reset_exposure() -> void:
    _detection_confirmed = false
    _player_detected = false

    for entry in _cameras.values():
        var detection: DetectionState = entry["detection"]
        detection.reset()

        var player_detection: DetectionState = (
            entry["player_detection"]
        )

        player_detection.reset()


func get_exposure_ratio(camera_id: String) -> float:
    if not _cameras.has(camera_id):
        return 0.0

    var detection: DetectionState = (
        _cameras[camera_id]["detection"]
    )

    var player_detection: DetectionState = (
        _cameras[camera_id]["player_detection"]
    )

    return maxf(
        detection.get_exposure_ratio(),
        player_detection.get_exposure_ratio()
    )


func get_max_exposure_ratio() -> float:
    var ratio: float = 0.0

    for camera_id in _cameras:
        ratio = maxf(
            ratio,
            get_exposure_ratio(camera_id)
        )

    return ratio


func get_camera_information(camera_id: String) -> Dictionary:
    if not _cameras.has(camera_id):
        return {}

    var entry: Dictionary = _cameras[camera_id]
    var camera: SecurityCamera = entry["camera"]

    if not is_instance_valid(camera):
        return {}

    if not is_instance_valid(camera.optical_origin):
        return {}

    return {
        "id": camera_id,
        "position": camera.optical_origin.global_position,
        "direction": camera.get_view_direction(),
        "powered": camera.is_operational(),
        "enabled": _enabled,
        "detection_range": camera.detection_range,
        "field_of_view": CameraDetector.DEFAULT_FIELD_OF_VIEW,
        "max_altitude": entry["max_altitude"],
        "exposure_ratio": get_exposure_ratio(camera_id)
    }


func update_surveillance(
    target_position: Vector3,
    delta: float,
    target_available: bool = true
) -> void:
    update_targets(
        target_position,
        target_available,
        Vector3.ZERO,
        false,
        delta
    )


func update_targets(
    drone_position: Vector3,
    drone_available: bool,
    player_position: Vector3,
    player_available: bool,
    delta: float
) -> void:
    remove_invalid_cameras()

    if not _enabled or _detection_confirmed:
        return

    if not is_finite(delta) or delta < 0.0:
        return

    for camera_id in get_camera_ids():
        if not _cameras.has(camera_id):
            continue

        var entry: Dictionary = _cameras[camera_id]

        var drone_detection: DetectionState = (
            entry["detection"]
        )

        var player_detection: DetectionState = (
            entry["player_detection"]
        )

        drone_detection.update(
            drone_available
            and is_target_exposed(entry, drone_position),
            delta
        )

        player_detection.update(
            player_available
            and is_target_exposed(entry, player_position),
            delta
        )

        if drone_detection.is_detected():
            _detection_confirmed = true
            drone_detected.emit(camera_id)
            return

        if player_detection.is_detected():
            _detection_confirmed = true
            _player_detected = true
            player_detected.emit(camera_id)
            return


func is_target_exposed(
    entry: Dictionary,
    target_position: Vector3
) -> bool:
    var camera: SecurityCamera = entry["camera"]

    if not is_instance_valid(camera):
        return false

    if not camera.is_operational():
        return false

    if not is_instance_valid(camera.optical_origin):
        return false

    if entry.get("spatial_detection", false):
        return (
            camera.is_position_in_view(target_position)
            and has_clear_line_of_sight(
                camera,
                target_position
            )
        )

    var inside_area := CameraDetector.is_inside_detection_area(
        camera.optical_origin.global_position,
        camera.get_view_direction(),
        target_position,
        camera.detection_range,
        CameraDetector.DEFAULT_FIELD_OF_VIEW,
        entry["max_altitude"]
    )

    if not inside_area:
        return false

    return has_clear_line_of_sight(
        camera,
        target_position
    )


func remove_invalid_cameras() -> void:
    for camera_id in _cameras.keys():
        var entry: Dictionary = _cameras[camera_id]

        if not is_instance_valid(entry["camera"]):
            unregister_camera(camera_id)


func is_player_detected() -> bool:
    return _detection_confirmed and _player_detected


func is_target_detected() -> bool:
    return _detection_confirmed


func has_clear_line_of_sight(
    camera: SecurityCamera,
    target_position: Vector3
) -> bool:
    var world := camera.get_world_3d()

    if world == null:
        return false

    var origin := camera.optical_origin.global_position
    var direction := origin.direction_to(target_position)
    var distance := origin.distance_to(target_position)

    if distance <= 0.15:
        return false

    var query := PhysicsRayQueryParameters3D.create(
        origin + direction * 0.05,
        target_position
    )

    query.collide_with_areas = false
    query.collide_with_bodies = true
    query.hit_from_inside = true

    var result := world.direct_space_state.intersect_ray(query)

    if result.is_empty():
        return true

    var collider = result.get("collider")

    if collider is CharacterBody3D or collider is RigidBody3D:
        return collider.global_position.distance_to(
            target_position
        ) <= 1.5

    return false
