extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const WORLD_SIZE := 4000.0
const ORIGINAL_SIZE := 1000.0
const CHUNK_SIZE := 200.0

const WORLD_HALF := WORLD_SIZE * 0.5
const ORIGINAL_HALF := ORIGINAL_SIZE * 0.5

const CITY_ENTRANCE := Vector2(-458.272, 328.199)
const CITY_CENTER := Vector2(-800.0, 600.0)
const CITY_SIZE := Vector2(600.0, 600.0)

const CITY_HEIGHT := 0.0
const CITY_BLEND_DISTANCE := 120.0

const NEAR_GRID_STEP := 4.0
const MEDIUM_GRID_STEP := 8.0
const FAR_GRID_STEP := 20.0

const NEAR_DISTANCE := 200.0
const MEDIUM_DISTANCE := 400.0
const LOAD_DISTANCE := 800.0
const UNLOAD_DISTANCE := 1000.0

const UPDATE_INTERVAL := 0.5
const GENERATION_BUDGET := 1

const WORLD_SEED := 73127


static func world_enabled() -> bool:
    return AerovexFeatures.enabled("world-expansion")


static func city_enabled() -> bool:
    return AerovexFeatures.enabled("southwest-city")


static func vegetation_enabled() -> bool:
    return "--preview-vegetation-expansion" in OS.get_cmdline_user_args()


static func cerrado_enabled() -> bool:
    return AerovexFeatures.enabled("cerrado-biome")


static func profiling_enabled() -> bool:
    return "--profile-world-streaming" in OS.get_cmdline_user_args()


static func city_bounds() -> Rect2:
    return Rect2(
        CITY_CENTER - CITY_SIZE * 0.5,
        CITY_SIZE
    )


static func world_bounds() -> Rect2:
    return Rect2(
        Vector2(-WORLD_HALF, -WORLD_HALF),
        Vector2(WORLD_SIZE, WORLD_SIZE)
    )


static func original_bounds() -> Rect2:
    return Rect2(
        Vector2(-ORIGINAL_HALF, -ORIGINAL_HALF),
        Vector2(ORIGINAL_SIZE, ORIGINAL_SIZE)
    )
