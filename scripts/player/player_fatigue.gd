extends RefCounted

enum Stage {
    RESTED,
    DROWSY,
    TIRED,
    VERY_TIRED,
    EXHAUSTED,
    CRITICAL
}

const WAKE_HOUR := 23.0
const SLEEP_LIMIT := 6.0
const NIGHT_DURATION := 7.0

var stage: Stage = Stage.RESTED
var energy: float = 100.0

var walk_multiplier: float = 1.0
var sprint_multiplier: float = 1.0

var rest_quality: float = 1.0
var elapsed_hours: float = 0.0


func update(hour: float) -> void:
    elapsed_hours = clampf(
        fposmod(hour - WAKE_HOUR, 24.0),
        0.0,
        NIGHT_DURATION
    )

    var ratio := elapsed_hours / NIGHT_DURATION

    energy = clampf(
        100.0 * rest_quality * (1.0 - pow(ratio, 2.5)),
        0.0,
        100.0
    )

    var base_walk := 1.0
    var base_sprint := 1.0

    var poor_rest := rest_quality < 0.90

    var critical_at := 6.5 if poor_rest else 6.75
    var exhausted_at := 6.0 if poor_rest else 6.5
    var very_tired_at := 5.5 if poor_rest else 6.0
    var tired_at := 4.5 if poor_rest else 5.5
    var drowsy_at := 3.0 if poor_rest else 4.5

    if elapsed_hours >= critical_at:
        stage = Stage.CRITICAL
        base_walk = 0.80
        base_sprint = 0.60

    elif elapsed_hours >= exhausted_at:
        stage = Stage.EXHAUSTED
        base_walk = 0.90
        base_sprint = 0.70

    elif elapsed_hours >= very_tired_at:
        stage = Stage.VERY_TIRED
        base_walk = 0.95
        base_sprint = 0.80

    elif elapsed_hours >= tired_at:
        stage = Stage.TIRED
        base_sprint = 0.90

    elif elapsed_hours >= drowsy_at:
        stage = Stage.DROWSY

    else:
        stage = Stage.RESTED

    var rest_penalty := clampf(
        (1.0 - rest_quality) / 0.35,
        0.0,
        1.0
    )

    walk_multiplier = base_walk * lerpf(
        1.0, 0.90, rest_penalty
    )

    sprint_multiplier = base_sprint * lerpf(
        1.0, 0.80, rest_penalty
    )


func get_status() -> String:
    match stage:
        Stage.RESTED:
            return "Descansado"
        Stage.DROWSY:
            return "Sono leve"
        Stage.TIRED:
            return "Cansado"
        Stage.VERY_TIRED:
            return "Muito cansado"
        Stage.EXHAUSTED:
            return "Exausto"
        Stage.CRITICAL:
            return "Exaustão crítica"

    return "Desconhecido"


func needs_sleep() -> bool:
    return elapsed_hours >= NIGHT_DURATION


func restore_rest(quality: float = 1.0) -> void:
    rest_quality = clampf(quality, 0.0, 1.0)
    update(WAKE_HOUR)


func get_information() -> Dictionary:
    return {
        "energy": energy,
        "stage": int(stage),
        "status": get_status(),
        "rest_quality": rest_quality,
        "walk_multiplier": walk_multiplier,
        "sprint_multiplier": sprint_multiplier,
        "elapsed_hours": elapsed_hours,
        "needs_sleep": needs_sleep()
    }
