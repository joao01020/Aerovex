extends RefCounted

const MAX_PAIRS := 126
const MIN_LIT := 2
const MAX_LIT := 5
const LIT_BUILDING_FRACTION := 0.40
const LANDMARK_DARK_RADIUS := 25.0

const LANDMARKS := [
    Vector2(-78.5, -29.5),
    Vector2(0.0, -36.0),
    Vector2(-36.0, 36.0)
]


static func apply(
    transforms: Array[Transform3D],
    colors: Array[Color],
    groups: Array[Dictionary],
    seed_value: int,
    first_pair: int
) -> void:
    var pair_id := first_pair
    var chosen := select_lit_buildings(groups)

    print(
        "[SmallBuildingNight] Selected: ", chosen.size(),
        " | Dark: ", groups.size() - chosen.size()
    )

    for group in groups:
        var center: Vector3 = group["origin"]
        if not chosen.has(center):
            for index in range(int(group["start"]), int(group["end"])):
                colors[index].a = 0.0

            print("[SmallBuildingNight] Dark building: ", center)
            continue

        var candidates: Array[Dictionary] = []

        for index in range(int(group["start"]), int(group["end"])):
            var pose := transforms[index]
            var tint := colors[index]

            # Disable automatic whole-panel illumination.
            colors[index].a = 0.0

            var size := pose.basis.get_scale().abs()
            if pose.origin.y < 3.0 or size.y < 0.45 or size.y > 5.5:
                continue

            var front := size.x > size.z
            var span := size.x if front else size.z
            var thickness := size.z if front else size.x
            if span < 0.45 or thickness > 0.25:
                continue

            if span <= 2.5:
                candidates.append({"index": index})
                continue

            # A wide strip is divided visually only at selected cells.
            # Dark glass stays as a single original instance.
            var columns := 6
            var width := span / float(columns)
            var sign_value := 1.0

            if front and pose.origin.z < center.z:
                sign_value = -1.0
            elif not front and pose.origin.x < center.x:
                sign_value = -1.0

            for col in range(columns):
                var along := (float(col) + 0.5) * width - span * 0.5
                var offset := Vector3(along, 0, sign_value * (thickness * 0.5 + 0.009))
                var cell_size := Vector3(width - 0.10, size.y - 0.08, 0.006)

                if not front:
                    offset = Vector3(offset.z, 0, offset.x)
                    cell_size = Vector3(cell_size.z, cell_size.y, cell_size.x)

                candidates.append({
                    "index": -1,
                    "pose": Transform3D(Basis.IDENTITY.scaled(cell_size), pose.origin + offset),
                    "color": tint
                })

        var rng := RandomNumberGenerator.new()
        rng.seed = seed_value + hash(center) + 31891

        for i in range(candidates.size() - 1, 0, -1):
            var j := rng.randi_range(0, i)
            var temp := candidates[i]
            candidates[i] = candidates[j]
            candidates[j] = temp

        var target := mini(
            rng.randi_range(MIN_LIT, MAX_LIT),
            mini(floori(candidates.size() / 2.0), MAX_PAIRS - pair_id)
        )
        target = maxi(target, 0)

        for i in range(target):
            set_candidate(transforms, colors, candidates[i], 3 + pair_id * 2)
            set_candidate(transforms, colors, candidates[target + i], 2 + pair_id * 2)
            pair_id += 1

        print(
            "[SmallBuildingNight] Position: ", center,
            " | Illuminated: ", target,
            " | Candidates: ", candidates.size()
        )

        if target < MIN_LIT:
            push_warning("[SmallBuildingNight] Not enough windows or pair slots")


static func set_candidate(
    transforms: Array[Transform3D],
    colors: Array[Color],
    candidate: Dictionary,
    code: int
) -> void:
    var index := int(candidate["index"])
    if index >= 0:
        colors[index].a = float(code) / 255.0
        return

    var tint: Color = candidate["color"]
    tint.a = float(code) / 255.0
    transforms.append(candidate["pose"])
    colors.append(tint)


static func select_lit_buildings(groups: Array[Dictionary]) -> Dictionary:
    var selected: Dictionary = {}

    if groups.is_empty():
        return selected

    var target := maxi(1, roundi(groups.size() * LIT_BUILDING_FRACTION))

    for slot in range(target):
        var best := Vector3.INF
        var best_score := -INF

        for group in groups:
            var center: Vector3 = group["origin"]
            if selected.has(center):
                continue

            var point := Vector2(center.x, center.z)
            var landmark_distance := INF

            for landmark in LANDMARKS:
                landmark_distance = minf(
                    landmark_distance, point.distance_to(landmark)
                )

            var separation := 80.0

            for value in selected:
                var other: Vector3 = value
                separation = minf(
                    separation,
                    point.distance_to(Vector2(other.x, other.z))
                )

            var score := (
                minf(landmark_distance, 45.0) * 0.8
                + separation * 1.1
            )

            # Prefer buildings away from the major illuminated blocks.
            if landmark_distance < LANDMARK_DARK_RADIUS:
                score -= 1000.0

            if score > best_score:
                best_score = score
                best = center

        if best.is_finite():
            selected[best] = true

    return selected
