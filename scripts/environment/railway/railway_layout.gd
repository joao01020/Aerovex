extends RefCounted

const CENTER_X := -280.0
const GROUND_HEIGHT := 0.0

const CORRIDOR_WIDTH := 12.0
const TERRAIN_TRANSITION := 16.0

const TRACK_SPACING := 4.5
const TRACK_GAUGE := 1.435
const SEGMENT_LENGTH := 50.0


static func shape_height(
    x: float,
    original_height: float
) -> float:
    var distance := absf(x - CENTER_X)

    var influence := 1.0 - smoothstep(
        CORRIDOR_WIDTH * 0.5,
        CORRIDOR_WIDTH * 0.5 + TERRAIN_TRANSITION,
        distance
    )

    return lerpf(
        original_height,
        GROUND_HEIGHT,
        influence
    )
