extends RefCounted

const CROSSING_Z := 18.0
const CENTER_X := 116.0

const DEPTH := 4.0
const WATER_LEVEL := -1.2

const BRIDGE_LENGTH := 32.0
const BRIDGE_WIDTH := 10.0


static func center_at(z: float) -> float:
    var offset := z - CROSSING_Z

    return CENTER_X \
        + sin(offset * 0.025) * 7.0 \
        + sin(offset * 0.061) * 2.5


static func half_width_at(z: float) -> float:
    return 8.0 \
        + sin(z * 0.043) * 1.4 \
        + sin(z * 0.091) * 0.6


static func shape_height(
    x: float,
    z: float,
    original_height: float
) -> float:
    var distance := absf(x - center_at(z))
    var half_width := half_width_at(z)

    var bank_blend := 1.0 - smoothstep(
        half_width * 0.45,
        half_width + 5.0,
        distance
    )

    var bed_variation := (
        sin(x * 0.37 + z * 0.21) * 0.16
        + sin(z * 0.47) * 0.12
    )

    var height := lerpf(
        original_height,
        -DEPTH + bed_variation,
        bank_blend
    )

    # Flatten the bridge approaches.
    var crossing_blend := 1.0 - smoothstep(
        5.0,
        13.0,
        absf(z - CROSSING_Z)
    )

    var approach_blend := smoothstep(
        half_width + 3.0,
        half_width + 6.0,
        distance
    )

    var corridor_blend := smoothstep(
        86.0,
        90.0,
        x
    ) * (1.0 - smoothstep(148.0, 160.0, x))

    return lerpf(
        height,
        0.0,
        crossing_blend * approach_blend * corridor_blend
    )
