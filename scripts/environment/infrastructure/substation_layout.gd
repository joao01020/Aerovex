extends RefCounted

const CENTER := Vector3(45.0, 0.0, 145.0)
const WIDTH := 35.0
const LENGTH := 30.0
const ROTATION := 0.34906585
const TERRAIN_MARGIN := 10.0


static func shape_height(
    x: float,
    z: float,
    original_height: float,
    platform_height: float
) -> float:
    var offset := Vector3(
        x - CENTER.x,
        0.0,
        z - CENTER.z
    ).rotated(Vector3.UP, -ROTATION)

    var dx := maxf(
        absf(offset.x) - WIDTH * 0.5 - 4.0,
        0.0
    )

    var dz := maxf(
        absf(offset.z) - LENGTH * 0.5 - 4.0,
        0.0
    )

    var distance := Vector2(dx, dz).length()

    var influence := 1.0 - smoothstep(
        0.0,
        TERRAIN_MARGIN,
        distance
    )

    return lerpf(
        original_height,
        platform_height,
        influence
    )
