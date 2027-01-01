extends RefCounted

const DEFAULTS := {
    "world-expansion": true,
    "southwest-city": true,
    "cerrado-biome": true,
    "expansion-lod": true,
    "expansion-physics-lod": true,
    "expansion-lake": true,
    "lake-water-v3": true,
    "lake-shoreline": true,
    "lake-glints": true,
    "lake-lod": true,
    "lake-shader-optimization": true,
    "lake-shoreline-culling": true,
    "camera-distance-culling": true,
    "drone-altitude-limit": true,
    "drone-telemetry": true,
    "drone-battery-failsafe": true,
    "drone-return-to-home": true,
    "drone-rth-obstacles": true,
    "drone-rth-yaw": true,
    "drone-rth-manual": true,
    "drone-rth-signal-loss": true,
    "drone-radio-simulation": true,
    "drone-signal-obstacles": true,
    "drone-fpv-interference": true,
    "drone-radio-range-v2": true,
    "drone-world-geofence": true,
    "drone-charging-station": true,
    "drone-damaged-recovery": true,
    "drone-repair-station": true,
    "drone-repair-economy": true,
    "drone-maintenance-ui": true,
    "drone-maintenance-notifications": true,
}

static var initialized := false
static var arguments := PackedStringArray()
static var overrides: Dictionary = {}


static func initialize() -> void:
    if initialized:
        return

    initialized = true
    arguments = OS.get_cmdline_user_args()

    for argument in arguments:
        if argument.begins_with("--disable-feature="):
            var feature := argument.get_slice("=", 1)
            overrides[feature] = false


static func enabled(feature: String) -> bool:
    initialize()

    if overrides.has(feature):
        return bool(overrides[feature])

    if "--legacy-preview-flags" in arguments:
        return ("--preview-" + feature) in arguments

    if ("--preview-" + feature) in arguments:
        return true

    return bool(DEFAULTS.get(feature, false))
