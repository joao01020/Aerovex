extends RefCounted

const HOUSE_ORIGIN := Vector3(65.5, 0.0, -6.5)
const WALL_THICKNESS := 0.18
const DOOR_WIDTH := 1.12
const DOOR_HEIGHT := 2.12
const FLOOR_HEIGHT := 0.24


static func matches(origin: Vector3) -> bool:
    return origin.distance_to(HOUSE_ORIGIN) < 0.05


static func build(
    city: Node3D,
    base: Vector3,
    size_value: Vector3,
    color: Color
) -> void:

    var width := size_value.x
    var depth := size_value.z
    var height := size_value.y + 0.43

    var bottom := base.y - 0.03
    var center_y := bottom + height * 0.5

    var front_z := base.z - depth * 0.5
    var back_z := base.z + depth * 0.5

    var side_width := (width - DOOR_WIDTH) * 0.5
    var side_offset := DOOR_WIDTH * 0.5 + side_width * 0.5

    # Parede frontal esquerda.
    city.create_box(
        Vector3(
            base.x - side_offset,
            center_y,
            front_z + WALL_THICKNESS * 0.5
        ),
        Vector3(side_width, height, WALL_THICKNESS),
        color,
        true
    )

    # Parede frontal direita.
    city.create_box(
        Vector3(
            base.x + side_offset,
            center_y,
            front_z + WALL_THICKNESS * 0.5
        ),
        Vector3(side_width, height, WALL_THICKNESS),
        color,
        true
    )

    # Parede acima da porta.
    var lintel_bottom := base.y + FLOOR_HEIGHT + DOOR_HEIGHT
    var lintel_height := bottom + height - lintel_bottom

    if lintel_height > 0.0:
        city.create_box(
            Vector3(
                base.x,
                lintel_bottom + lintel_height * 0.5,
                front_z + WALL_THICKNESS * 0.5
            ),
            Vector3(
                DOOR_WIDTH,
                lintel_height,
                WALL_THICKNESS
            ),
            color,
            true
        )

    # Parede traseira.
    city.create_box(
        Vector3(
            base.x,
            center_y,
            back_z - WALL_THICKNESS * 0.5
        ),
        Vector3(width, height, WALL_THICKNESS),
        color,
        true
    )

    # Paredes laterais.
    for side in [-1.0, 1.0]:
        city.create_box(
            Vector3(
                base.x + float(side) * (
                    width * 0.5 - WALL_THICKNESS * 0.5
                ),
                center_y,
                base.z
            ),
            Vector3(
                WALL_THICKNESS,
                height,
                depth - WALL_THICKNESS * 2.0
            ),
            color,
            true
        )

    # Piso interno.
    city.create_box(
        base + Vector3(0, FLOOR_HEIGHT * 0.5, 0),
        Vector3(width - 0.04, FLOOR_HEIGHT, depth - 0.04),
        Color("#77716a"),
        true
    )

    print("[LorenaHome] Accessible walls generated.")
