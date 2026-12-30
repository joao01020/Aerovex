extends RefCounted

const POSITION := Vector3(-36.0, 0.0, -72.0)

const SITE_SIZE := Vector2(26.0, 26.0)
const FENCE_HEIGHT := 2.5

const SURFACE_HEIGHT := 0.2
const UNDERGROUND_HEIGHT := -5.0

const INTERIOR_SIZE := Vector2(24.0, 24.0)

const ENTRANCE_WIDTH := 4.0
const ENTRANCE_LENGTH := 12.0

const ENTRANCE_MIN := Vector2(-40.0, -80.0)
const ENTRANCE_MAX := Vector2(-36.0, -68.0)

const PARKING_SPACES := 8
const PARKING_SPACE_WIDTH := 2.5
const PARKING_SPACE_LENGTH := 5.0


static func entrance_rect() -> Rect2:
    return Rect2(
        ENTRANCE_MIN,
        ENTRANCE_MAX - ENTRANCE_MIN
    )


static func intersects_entrance(area: Rect2) -> bool:
    return area.intersects(entrance_rect())


static func subtract_entrance(area: Rect2) -> Array[Rect2]:
    var sections: Array[Rect2] = []
    var opening := area.intersection(entrance_rect())

    if not opening.has_area():
        sections.append(area)
        return sections

    var candidates: Array[Rect2] = [
        Rect2(
            area.position,
            Vector2(area.size.x, opening.position.y - area.position.y)
        ),
        Rect2(
            Vector2(area.position.x, opening.end.y),
            Vector2(area.size.x, area.end.y - opening.end.y)
        ),
        Rect2(
            Vector2(area.position.x, opening.position.y),
            Vector2(
                opening.position.x - area.position.x,
                opening.size.y
            )
        ),
        Rect2(
            Vector2(opening.end.x, opening.position.y),
            Vector2(
                area.end.x - opening.end.x,
                opening.size.y
            )
        )
    ]

    for section in candidates:
        if section.has_area():
            sections.append(section)

    return sections
