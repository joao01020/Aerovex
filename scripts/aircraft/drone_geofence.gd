extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const Config = preload(
    "res://scripts/environment/expansion/expansion_config.gd"
)

const WARNING_DISTANCE := 250.0
const RETURN_DISTANCE := 150.0
const BRAKE_DISTANCE := 100.0
const STOP_DISTANCE := 50.0

var enabled := false
var bounds := Rect2()
var edge_distance := INF
var previous_zone := 0


func initialize() -> void:
    enabled = (
        Config.world_enabled()
        and AerovexFeatures.enabled("drone-world-geofence")
    )

    bounds = Config.world_bounds()

    if enabled:
        print("[Geofence] Enabled")
        print("[Geofence] Bounds: ", bounds)


func update(position: Vector3) -> void:
    if not enabled:
        return

    edge_distance = minf(
        minf(
            position.x - bounds.position.x,
            bounds.end.x - position.x
        ),
        minf(
            position.z - bounds.position.y,
            bounds.end.y - position.z
        )
    )

    var zone := 0

    if edge_distance <= STOP_DISTANCE:
        zone = 4
    elif edge_distance <= BRAKE_DISTANCE:
        zone = 3
    elif edge_distance <= RETURN_DISTANCE:
        zone = 2
    elif edge_distance <= WARNING_DISTANCE:
        zone = 1

    if zone != previous_zone:
        previous_zone = zone

        print(
            "[Geofence] Zone: ", zone,
            " | Edge distance: ",
            snappedf(edge_distance, 0.1)
        )


func should_return() -> bool:
    return enabled and edge_distance <= RETURN_DISTANCE


func warning() -> String:
    if not enabled:
        return ""

    if edge_distance <= STOP_DISTANCE:
        return "LIMITE TERRITORIAL ATINGIDO"

    if edge_distance <= WARNING_DISTANCE:
        return "APROXIMANDO-SE DO LIMITE"

    return ""


func outward_factor(distance: float) -> float:
    return smoothstep(
        STOP_DISTANCE,
        BRAKE_DISTANCE,
        distance
    )


func restrict_command(
    position: Vector3,
    command: Vector3
) -> Vector3:
    if not enabled:
        return command

    var result := command

    # Positive X boundary.
    if result.x > 0.0:
        result.x *= outward_factor(
            bounds.end.x - position.x
        )

    # Negative X boundary.
    elif result.x < 0.0:
        result.x *= outward_factor(
            position.x - bounds.position.x
        )

    # Positive Z boundary.
    if result.z > 0.0:
        result.z *= outward_factor(
            bounds.end.y - position.z
        )

    # Negative Z boundary.
    elif result.z < 0.0:
        result.z *= outward_factor(
            position.z - bounds.position.y
        )

    return result
