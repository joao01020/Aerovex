extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const CENTER := Vector2(-100.0, 650.0)
const RADIUS := Vector2(175.0, 110.0)

const WATER_LEVEL := 0.0
const MAX_DEPTH := 5.0
const SHORE_BLEND := 40.0


static func enabled() -> bool:
    return (
        AerovexFeatures.enabled("world-expansion")
        and AerovexFeatures.enabled("expansion-lake")
    )


static func normalized_distance(
    point: Vector2
) -> float:
    var local := (point - CENTER) / RADIUS

    var angle := atan2(local.y, local.x)

    var variation := (
        sin(angle * 3.0) * 0.07
        + cos(angle * 5.0) * 0.04
        + sin(angle * 7.0) * 0.025
    )

    return local.length() / (1.0 + variation)


static func shape_height(
    x: float,
    z: float,
    original_height: float
) -> float:
    var distance := normalized_distance(
        Vector2(x, z)
    )

    if distance >= 1.35:
        return original_height

    var depth := (
        1.0 - smoothstep(0.0, 1.0, distance)
    ) * MAX_DEPTH

    var lake_height := WATER_LEVEL - depth

    if distance <= 1.0:
        return lake_height

    var shore_height := (
        WATER_LEVEL + (distance - 1.0) * 4.0
    )

    return lerpf(
        shore_height,
        original_height,
        smoothstep(1.0, 1.35, distance)
    )
