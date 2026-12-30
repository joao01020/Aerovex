extends RefCounted

enum Status {
    SAFE,
    EXPOSED,
    PLAYER_DETECTED,
    DRONE_DETECTED,
    UNAVAILABLE
}


func collect(world: Node) -> Dictionary:
    var surveillance = world.find_child(
        "SurveillanceService",
        true,
        false
    )

    var missions = world.get_node_or_null(
        "MissionService"
    )

    var result := {
        "status": Status.UNAVAILABLE,
        "exposure": 0,
        "compromised": false
    }

    if missions != null:
        result["compromised"] = (
            missions.has_security_incident()
        )

    if surveillance == null:
        return result

    if surveillance.is_target_detected():
        result["status"] = (
            Status.PLAYER_DETECTED
            if surveillance.is_player_detected()
            else Status.DRONE_DETECTED
        )

        result["exposure"] = 100

    elif surveillance.is_enabled():
        var exposure := clampi(
            roundi(
                surveillance.get_max_exposure_ratio()
                * 100.0
            ),
            0,
            100
        )

        result["exposure"] = exposure

        result["status"] = (
            Status.EXPOSED
            if exposure > 0
            else Status.SAFE
        )

    return result
