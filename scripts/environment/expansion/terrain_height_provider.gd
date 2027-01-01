extends RefCounted

const LakeLayout = preload(
    "res://scripts/environment/expansion/expansion_lake_layout.gd"
)

var lake_enabled := false

const Config = preload(
    "res://scripts/environment/expansion/expansion_config.gd"
)

var original_terrain: Node3D

var macro_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()

const SEAM_BLEND := 160.0


func initialize(terrain: Node3D) -> void:
    original_terrain = terrain
    lake_enabled = LakeLayout.enabled()

    macro_noise.seed = Config.WORLD_SEED
    macro_noise.frequency = 0.0025
    macro_noise.fractal_octaves = 3

    detail_noise.seed = Config.WORLD_SEED + 1
    detail_noise.frequency = 0.014
    detail_noise.fractal_octaves = 2


func get_height(x: float, z: float) -> float:
    var point := Vector2(x, z)

    var outside := maxf(
        absf(x),
        absf(z)
    ) - Config.ORIGINAL_HALF

    # Preserve the original terrain.
    if outside <= 0.0:
        return float(original_terrain.call("get_height", x, z))

    var natural := get_natural_height(point)

    if Config.city_enabled():
        natural = apply_city_grading(point, natural)

    # Match the original terrain at its boundary.
    if outside < SEAM_BLEND:
        var edge := Vector2(
            clampf(x, -Config.ORIGINAL_HALF, Config.ORIGINAL_HALF),
            clampf(z, -Config.ORIGINAL_HALF, Config.ORIGINAL_HALF)
        )

        var edge_height := float(
            original_terrain.call("get_height", edge.x, edge.y)
        )

        natural = lerpf(
            edge_height,
            natural,
            smoothstep(0.0, SEAM_BLEND, outside)
        )

    if lake_enabled:
        natural = LakeLayout.shape_height(
            x, z, natural
        )

    return natural


func get_natural_height(point: Vector2) -> float:
    var macro := macro_noise.get_noise_2d(
        point.x,
        point.y
    )

    var detail := detail_noise.get_noise_2d(
        point.x,
        point.y
    )

    var hills := pow(
        clampf((macro + 1.0) * 0.5, 0.0, 1.0),
        2.0
    ) * 48.0

    var natural_height := hills + detail * 3.0

    # Southwest: open, gently rolling cerrado.
    var cerrado_weight := (
        smoothstep(300.0, 750.0, -point.x)
        * smoothstep(150.0, 500.0, point.y)
    )

    var cerrado_height := macro * 2.5 + detail * 0.65

    return lerpf(
        natural_height,
        cerrado_height,
        cerrado_weight
    )


func apply_city_grading(
    point: Vector2,
    original_height: float
) -> float:
    var bounds := Config.city_bounds()

    var dx := maxf(
        0.0,
        maxf(
            bounds.position.x - point.x,
            point.x - bounds.end.x
        )
    )

    var dz := maxf(
        0.0,
        maxf(
            bounds.position.y - point.y,
            point.y - bounds.end.y
        )
    )

    var distance := Vector2(dx, dz).length()

    var weight := 1.0 - smoothstep(
        0.0,
        Config.CITY_BLEND_DISTANCE,
        distance
    )

    return lerpf(
        original_height,
        Config.CITY_HEIGHT,
        weight
    )
