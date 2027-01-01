extends RefCounted

# Aerovex urban architecture.
# Greater Sao Paulo inspired layout.

const CITY_SEED := 2026

const PRIMARY_ROAD_WIDTH := 8.0
const SECONDARY_ROAD_WIDTH := 6.5

const SIDEWALK_WIDTH := 1.8
const SIDEWALK_HEIGHT := 0.15
const CORNER_RADIUS := 4.0

const ROUNDABOUT_CENTER := Vector2(-54.0, 54.0)
const ROUNDABOUT_OUTER_RADIUS := 10.0
const ROUNDABOUT_INNER_RADIUS := 4.0

const PROTECTED_ROAD_X := -18.0

const WESTERN_AVENUE_X := -245.0
const RAILWAY_X := -280.0

const PLAYER_RESIDENCE := Vector2(29.5, -6.5)

const FOOTBALL_CENTER := Vector2(72.0, 72.0)
const FOOTBALL_SIZE := Vector2(16.0, 23.0)

const CENTRAL_PLAZA := Vector2.ZERO

const REMOVED_PARKS := [
    Vector2(-72.0, 72.0),
    Vector2(36.0, 72.0)
]

const PROTECTED_CONSTRUCTION_SITES := [
    Vector2(-72.0, 0.0),
    Vector2(-36.0, 0.0)
]

const WESTERN_EDIT_AREA := Rect2(
    Vector2(-86.0, -86.0),
    Vector2(64.0, 172.0)
)


static func is_western_edit_area(point: Vector2) -> bool:
    return WESTERN_EDIT_AREA.has_point(point)


static func is_removed_park(point: Vector2) -> bool:
    for center in REMOVED_PARKS:
        if point.distance_to(center) < 0.1:
            return true

    return false


static func get_roundabout_polygon(
    radius: float,
    segments: int = 64
) -> PackedVector2Array:
    var polygon := PackedVector2Array()

    for i in range(segments):
        var angle := TAU * float(i) / float(segments)

        polygon.append(
            ROUNDABOUT_CENTER
            + Vector2(cos(angle), sin(angle)) * radius
        )

    return polygon
