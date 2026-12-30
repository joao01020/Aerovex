extends RefCounted

const ENTRANCE_MIN := Vector2(-2.0, -6.0)
const ENTRANCE_MAX := Vector2(2.0, 2.0)

const SURFACE_HEIGHT := 0.2
const TICKET_HALL_HEIGHT := -4.0
const PLATFORM_HEIGHT := -9.0

const ENTRANCE_WIDTH := 4.0
const ENTRANCE_LENGTH := 8.0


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
