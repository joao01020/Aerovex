extends RefCounted

const PATH := "user://tutorial_preferences.cfg"
const VALID := ["new", "seen", "skipped", "completed"]
var flight := "new"
var mission := "new"
var persistence_enabled := true

func load_preferences() -> void:
    if not persistence_enabled:
        return
    var config := ConfigFile.new()
    if config.load(PATH) != OK:
        return
    var f := str(config.get_value("tutorials", "flight", "new"))
    var m := str(config.get_value("tutorials", "mission", "new"))
    flight = f if f in VALID else "new"
    mission = m if m in VALID else "new"

func set_choice(section: String, choice: String) -> void:
    if choice not in VALID:
        return
    if section == "flight":
        if flight == choice:
            return
        flight = choice
    elif section == "mission":
        if mission == choice:
            return
        mission = choice
    else:
        return
    if not persistence_enabled:
        return
    var config := ConfigFile.new()
    config.set_value("tutorials", "flight", flight)
    config.set_value("tutorials", "mission", mission)
    if config.save(PATH) != OK:
        push_warning("[Tutorial] Could not save tutorial preferences.")
