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

signal surveillance_changed(value: bool)
signal camera_registered(camera_id: String)
signal camera_removed(camera_id: String)
signal drone_detected(camera_id: String)

var _enabled: bool = false
var _cameras: Dictionary = {}
var _detection_confirmed: bool = false


func register_camera(
    camera: SecurityCamera,
    max_altitude: float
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

    var detection := DetectionState.new()

    _cameras[camera_id] = {
        "camera": camera,
        "max_altitude": max_altitude,
        "detection": detection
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

    for entry in _cameras.values():
        var detection: DetectionState = entry["detection"]
        detection.reset()


func get_exposure_ratio(camera_id: String) -> float:
    if not _cameras.has(camera_id):
        return 0.0

    var detection: DetectionState = (
        _cameras[camera_id]["detection"]
    )

    return detection.get_exposure_ratio()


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
    remove_invalid_cameras()

    if not _enabled or _detection_confirmed:
        return

    if not is_finite(delta) or delta < 0.0:
        return

    if not target_available or not target_position.is_finite():
        reset_exposure()
        return

    for camera_id in get_camera_ids():
        if not _cameras.has(camera_id):
            continue

        var entry: Dictionary = _cameras[camera_id]
        var camera: SecurityCamera = entry["camera"]
        var detection: DetectionState = entry["detection"]

        var exposed := false

        if (
            is_instance_valid(camera)
            and camera.is_operational()
            and is_instance_valid(camera.optical_origin)
        ):
            exposed = CameraDetector.is_inside_detection_area(
                camera.optical_origin.global_position,
                camera.get_view_direction(),
                target_position,
                camera.detection_range,
                CameraDetector.DEFAULT_FIELD_OF_VIEW,
                entry["max_altitude"]
            )

        detection.update(exposed, delta)

        if detection.is_detected():
            _detection_confirmed = true
            drone_detected.emit(camera_id)
            return


func remove_invalid_cameras() -> void:
    for camera_id in _cameras.keys():
        var entry: Dictionary = _cameras[camera_id]

        if not is_instance_valid(entry["camera"]):
            unregister_camera(camera_id)
