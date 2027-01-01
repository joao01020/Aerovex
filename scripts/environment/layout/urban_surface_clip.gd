extends RefCounted


static func subtract_rect(
    area: Rect2,
    cutout: Rect2
) -> Array[Rect2]:
    var result: Array[Rect2] = []
    var opening := area.intersection(cutout)

    if not opening.has_area():
        result.append(area)
        return result

    var candidates: Array[Rect2] = [
        Rect2(
            area.position,
            Vector2(
                area.size.x,
                opening.position.y - area.position.y
            )
        ),
        Rect2(
            Vector2(area.position.x, opening.end.y),
            Vector2(
                area.size.x,
                area.end.y - opening.end.y
            )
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

    for candidate in candidates:
        if candidate.has_area():
            result.append(candidate)

    return result


static func subtract_from_sections(
    sections: Array[Rect2],
    cutout: Rect2
) -> Array[Rect2]:
    var result: Array[Rect2] = []

    for section in sections:
        result.append_array(
            subtract_rect(section, cutout)
        )

    return result
