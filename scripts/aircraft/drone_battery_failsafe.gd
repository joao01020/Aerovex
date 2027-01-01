extends RefCounted

var enabled := false
var percentage := 100.0

const LOW := 30.0
const RETURN := 20.0
const CRITICAL := 15.0
const LANDING := 5.0


func exhausted() -> bool:
    return enabled and percentage <= 0.0


func sport_blocked() -> bool:
    return enabled and percentage <= CRITICAL


func emergency_landing() -> bool:
    return enabled and percentage <= LANDING


func horizontal_limit() -> float:
    if not enabled or percentage > CRITICAL:
        return INF

    if percentage <= LANDING:
        return 30.0 / 3.6

    if percentage <= 10.0:
        return lerpf(
            30.0, 60.0,
            (percentage - 5.0) / 5.0
        ) / 3.6

    return lerpf(
        60.0, 80.0,
        (percentage - 10.0) / 5.0
    ) / 3.6


func climb_limit() -> float:
    if not enabled or percentage > CRITICAL:
        return INF

    return clampf(
        percentage - LANDING,
        0.0, 10.0
    )


func warning() -> String:
    if not enabled:
        return ""

    if exhausted():
        return "ENERGIA ESGOTADA"

    if emergency_landing():
        return "POUSO DE EMERGÊNCIA"

    if percentage <= CRITICAL:
        return "BATERIA CRÍTICA"

    if percentage <= RETURN:
        return "RETORNE AO OPERADOR"

    if percentage <= LOW:
        return "BATERIA BAIXA"

    return ""
