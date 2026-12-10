extends RefCounted

signal progress_changed(value: float)
signal completed

enum Type {
    RECORDING,
    NETWORK_ACCESS,
    SERVER_ACCESS,
    FILE_RECOVERY,
    CUSTOM
}

var objective_id: String
var title: String
var description: String
var objective_type: Type

var required_progress: float
var progress: float = 0.0

var dependencies: Array[String] = []


func _init(
    id: String,
    objective_title: String,
    objective_description: String,
    type: Type,
    required: float = 1.0
) -> void:
    objective_id = id
    title = objective_title
    description = objective_description
    objective_type = type
    required_progress = maxf(required, 0.001)


func is_completed() -> bool:
    return progress >= required_progress


func get_progress_ratio() -> float:
    return clampf(
        progress / required_progress,
        0.0,
        1.0
    )


func get_progress_percentage() -> float:
    return get_progress_ratio() * 100.0


func advance(amount: float) -> bool:
    if is_completed():
        return false

    if not is_finite(amount) or amount <= 0.0:
        return false

    progress = minf(
        progress + amount,
        required_progress
    )

    progress_changed.emit(progress)

    if is_completed():
        completed.emit()

    return true


func complete() -> bool:
    if is_completed():
        return false

    return advance(required_progress - progress)


func reset() -> void:
    if progress == 0.0:
        return

    progress = 0.0
    progress_changed.emit(progress)


func add_dependency(id: String) -> bool:
    if id.is_empty():
        return false

    if id == objective_id:
        return false

    if dependencies.has(id):
        return false

    dependencies.append(id)

    return true


func get_information() -> Dictionary:
    return {
        "id": objective_id,
        "title": title,
        "description": description,
        "type": objective_type,
        "progress": progress,
        "required_progress": required_progress,
        "percentage": get_progress_percentage(),
        "completed": is_completed(),
        "dependencies": dependencies.duplicate()
    }
