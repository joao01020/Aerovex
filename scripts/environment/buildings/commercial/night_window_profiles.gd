extends RefCounted


static func pair_count(
    colors: Array[Color]
) -> int:

    var count := 0

    for color in colors:

        var code := roundi(color.a * 255.0)

        if code >= 2 and code <= 253:

            var pair_id := floori(
                float(code - 2) / 2.0
            )

            count = maxi(count, pair_id + 1)

    return count


static func shuffle_indices(
    order: Array[int],
    seed_value: int
) -> void:

    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value

    for i in range(order.size() - 1, 0, -1):

        var j := rng.randi_range(0, i)

        var temp := order[i]

        order[i] = order[j]
        order[j] = temp


static func apply_profiles(
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> void:

    if transforms.size() != colors.size():
        return

    var center := Vector2(-29.5, 29.5)

    for i in range(transforms.size()):
        var point := transforms[i].origin
        var offset := Vector2(point.x, point.z) - center

        if maxf(absf(offset.x), absf(offset.y)) <= 10.5:
            colors[i].a = 0.0

    print("[WindowProfile] Bank: All windows OFF")


static func residential_colors(
    count: int,
    fraction: float
) -> Array[Color]:

    var colors: Array[Color] = []
    var order: Array[int] = []

    for i in range(count):

        colors.append(
            Color(1.0, 1.0, 1.0, 0.0)
        )

        order.append(i)

    shuffle_indices(order, 20261226)

    var lit := clampi(
        roundi(count * fraction), 0, count
    )

    var pairs := mini(
        mini(lit, count - lit), 126
    )

    for i in range(lit):

        colors[order[i]].a = 1.0 / 255.0

    for i in range(pairs):

        colors[order[i]].a = (
            float(3 + i * 2) / 255.0
        )

        colors[order[lit + i]].a = (
            float(2 + i * 2) / 255.0
        )

    print(
        "[WindowProfile] Residential: ",
        lit, " lit | ", pairs, " pairs."
    )

    return colors


static func pair_positions(
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> PackedVector3Array:

    var positions := PackedVector3Array()

    positions.resize(pair_count(colors) * 2)

    for i in range(positions.size()):
        positions[i] = Vector3.INF

    for i in range(mini(
        transforms.size(),
        colors.size()
    )):

        var code := roundi(
            colors[i].a * 255.0
        )

        if code < 2 or code > 253:
            continue

        var index := code - 2

        if index < positions.size():
            positions[index] = transforms[i].origin

    return positions
