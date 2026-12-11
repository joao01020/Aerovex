extends RefCounted

signal programs_changed

var _programs: Dictionary = {}


func register_program(
    program_id: String,
    display_name: String,
    description: String,
    version: String
) -> bool:
    var id := program_id.strip_edges()

    if id.is_empty():
        return false

    if display_name.strip_edges().is_empty():
        return false

    if _programs.has(id):
        return false

    _programs[id] = {
        "id": id,
        "name": display_name,
        "description": description,
        "version": version
    }

    programs_changed.emit()

    return true


func has_program(program_id: String) -> bool:
    return _programs.has(program_id)


func get_program(program_id: String) -> Dictionary:
    if not has_program(program_id):
        return {}

    return _programs[program_id].duplicate(true)


func get_programs() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for program in _programs.values():
        result.append(program.duplicate(true))

    return result


func get_program_count() -> int:
    return _programs.size()


func remove_program(program_id: String) -> bool:
    if not _programs.has(program_id):
        return false

    _programs.erase(program_id)

    programs_changed.emit()

    return true
