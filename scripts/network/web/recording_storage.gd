extends RefCounted

signal recording_created(camera_id: String, recording_id: String)
signal recording_removed(camera_id: String, recording_id: String)

var _recordings: Dictionary = {}
var _sequence: int = 0


func create_motion_recording(camera_id: String) -> Dictionary:
    if camera_id.strip_edges().is_empty():
        return {}

    _sequence += 1

    var recording_id := "motion_%04d" % _sequence

    var recording := {
        "id": recording_id,
        "camera_id": camera_id,
        "filename": recording_id + ".mp4",
        "type": "motion",
        "duration": 12,
        "simulated": true
    }

    _recordings[recording_id] = recording

    recording_created.emit(camera_id, recording_id)

    return recording.duplicate(true)


func get_recordings(camera_id: String) -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for recording in _recordings.values():
        if recording["camera_id"] == camera_id:
            result.append(recording.duplicate(true))

    return result


func get_recording(recording_id: String) -> Dictionary:
    if not _recordings.has(recording_id):
        return {}

    return _recordings[recording_id].duplicate(true)


func has_recording(recording_id: String) -> bool:
    return _recordings.has(recording_id)


func remove_recording(
    camera_id: String,
    recording_id: String
) -> bool:
    if not has_recording(recording_id):
        return false

    if _recordings[recording_id]["camera_id"] != camera_id:
        return false

    _recordings.erase(recording_id)

    recording_removed.emit(camera_id, recording_id)

    return true


func get_recording_count() -> int:
    return _recordings.size()
