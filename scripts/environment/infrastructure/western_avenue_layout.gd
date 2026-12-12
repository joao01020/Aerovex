extends RefCounted

const CENTER_X := -245.0
const WIDTH := 16.0
const START_Z := -120.0
const END_Z := 180.0
const SURFACE_HEIGHT := 0.08
const JUNCTIONS := [-48.0, -12.0, 20.0, 48.0]


static func approach_height(
    x: float,
    original_height: float
) -> float:
    var influence := 1.0 - smoothstep(
        -229.0, -200.0, x
    )

    return lerpf(
        original_height,
        SURFACE_HEIGHT,
        influence
    )


static func shape_height(
    x: float,
    z: float,
    original_height: float
) -> float:
    var lateral := 1.0 - smoothstep(
        WIDTH * 0.5 + 4.0,
        WIDTH * 0.5 + 18.0,
        absf(x - CENTER_X)
    )

    var longitudinal := (
        smoothstep(START_Z - 16.0, START_Z, z)
        * (1.0 - smoothstep(END_Z, END_Z + 16.0, z))
    )

    return lerpf(
        original_height,
        SURFACE_HEIGHT - 0.02,
        lateral * longitudinal
    )


static func near_junction(z: float) -> bool:
    for junction in JUNCTIONS:
        if absf(z - float(junction)) < 6.0:
            return true

    return false
