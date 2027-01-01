extends RefCounted

# Urban redevelopment plot registry.
# Coordinates use the world X/Z plane.

const BLOCK_SIZE := 28.0

const PROTECTED_PLOTS := {
    Vector2(-72.0, 0.0): "advanced_construction",
    Vector2(-36.0, 0.0): "construction_site",
    Vector2(-36.0, -36.0): "reconnaissance",
    Vector2(0.0, 36.0): "pulse",
    Vector2(0.0, 0.0): "central_area",
    Vector2(0.0, -36.0): "commercial_parking",
    Vector2(72.0, 72.0): "football_court"
}

const REDEVELOPMENT_PLOTS := [
    Vector2(-72.0, -36.0),
    Vector2(-72.0, 36.0),
    Vector2(-36.0, 36.0)
]


static func is_protected(center: Vector2) -> bool:
    return PROTECTED_PLOTS.has(center)


static func can_redevelop(center: Vector2) -> bool:
    return (
        not is_protected(center)
        and REDEVELOPMENT_PLOTS.has(center)
    )


static func get_bounds(center: Vector2) -> Rect2:
    return Rect2(
        center - Vector2.ONE * BLOCK_SIZE * 0.5,
        Vector2.ONE * BLOCK_SIZE
    )
