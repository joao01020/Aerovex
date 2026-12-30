extends RefCounted

const LIT_HOUSE_FRACTION := 0.25
const MAX_PAIRS := 126


static func build(
    houses: Dictionary,
    transforms: Array[Transform3D],
    event_points: Array[Vector3],
    seed_value: int
) -> Dictionary:
    var colors: Array[Color] = []
    colors.resize(transforms.size())
    colors.fill(Color(1.0, 1.0, 1.0, 0.0))

    var eligible: Array[Vector3] = []
    for key in houses:
        if not houses[key].is_empty():
            eligible.append(key)

    var protected: Dictionary = {}
    for point in event_points:
        var nearest := Vector3.INF
        var distance := INF
        for house in eligible:
            var d := Vector2(house.x, house.z).distance_squared_to(
                Vector2(point.x, point.z)
            )
            if d < distance:
                distance = d
                nearest = house
        if nearest.is_finite():
            protected[nearest] = point

    var candidates: Array[Vector3] = []
    for house in eligible:
        if not protected.has(house):
            candidates.append(house)

    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value + 73191
    for i in range(candidates.size() - 1, 0, -1):
        var j := rng.randi_range(0, i)
        var temp := candidates[i]
        candidates[i] = candidates[j]
        candidates[j] = temp

    var lit_budget := mini(
        eligible.size(),
        maxi(protected.size(), floori(eligible.size() * LIT_HOUSE_FRACTION))
    )

    var active: Array[Vector3] = []
    var future: Array[Vector3] = []

    # Code 1: permanently eligible lit window; no random switch-off.
    for house in protected:
        var indices: Array = houses[house]
        var best := int(indices[0])
        var nearest_distance := INF
        var point: Vector3 = protected[house]
        for value in indices:
            var idx := int(value)
            var d := transforms[idx].origin.distance_squared_to(point)
            if d < nearest_distance:
                best = idx
                nearest_distance = d

        colors[best].a = 1.0 / 255.0
        active.append(house)

    # Existing dynamic pair encoding, confined to one selected house.
    # Neither member of a pair belongs to a permanently dark residence.
    var pair_id := 0
    for i in range(lit_budget - protected.size()):
        var house := candidates[i]
        var indices: Array = houses[house]
        var first := rng.randi_range(0, indices.size() - 1)
        var best := int(indices[first])
        if indices.size() >= 2 and pair_id < MAX_PAIRS:
            var second := (first + rng.randi_range(1, indices.size() - 1)) % indices.size()
            colors[best].a = float(3 + 2 * pair_id) / 255.0
            colors[int(indices[second])].a = float(2 + 2 * pair_id) / 255.0
            pair_id += 1
        else:
            colors[best].a = 1.0 / 255.0

        active.append(house)
        future.append(house)

    return {
        "colors": colors,
        "active": active,
        "protected": protected.keys(),
        "future": future,
        "house_count": eligible.size()
    }
