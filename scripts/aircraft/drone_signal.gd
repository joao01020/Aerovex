extends RefCounted

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

var quality: float = 100.0
var bars: int = 4
var distance: float = 0.0

var video_quality: float = 100.0

const MAX_RANGE := 3000.0
const BALANCED_RANGE := 2000.0

var balanced_range_enabled := (
    AerovexFeatures.enabled("drone-radio-range-v2")
)
const FULL_SIGNAL_RANGE := 300.0
const SCAN_INTERVAL := 0.5
const OBSTACLE_TOLERANCE := 2.0

var radio_simulation := (
    AerovexFeatures.enabled("drone-radio-simulation")
)

var obstacle_enabled := (
    AerovexFeatures.enabled("drone-signal-obstacles")
)

var profile_enabled := (
    "--profile-drone-signal"
    in OS.get_cmdline_user_args()
)

var scan_elapsed := 0.5
var blocked_time := 0.0
var obstacle_penalty := 0.0
var target_penalty := 0.0
var profile_elapsed := 0.0

var test_quality := -1.0
var test_configured := false


func update(
    operator: Node3D,
    drone: Node3D,
    delta: float
) -> void:
    if not is_instance_valid(operator):
        return

    if not is_instance_valid(drone):
        return

    distance = operator.global_position.distance_to(
        drone.global_position
    )

    var target := 100.0

    if radio_simulation:
        target = 100.0 * (
            1.0 - smoothstep(
                FULL_SIGNAL_RANGE,
                BALANCED_RANGE if balanced_range_enabled else MAX_RANGE,
                distance
            )
        )

        if obstacle_enabled:
            update_obstacles(operator, drone, delta)

        target -= obstacle_penalty

        if not test_configured:
            configure_test()

        if test_quality >= 0.0:
            target = test_quality

        target = clampf(target, 0.0, 100.0)

        # Recover faster than the signal deteriorates.
        var rate := 45.0 if target > quality else 18.0

        quality = move_toward(
            quality, target, delta * rate
        )

    else:
        target = 100.0 * (
            1.0 - smoothstep(
                100.0, 1800.0, distance
            )
        )

        quality = move_toward(
            quality, target, delta * 35.0
        )

    video_quality = clampf(
        quality - (100.0 - quality) * 0.15,
        0.0, 100.0
    )

    update_bars()

    if radio_simulation and profile_enabled:
        profile_elapsed += delta

        if profile_elapsed >= 2.0:
            profile_elapsed = 0.0

            print(
                "[DroneRadio] Distance: ",
                snappedf(distance, 0.1),
                " | Signal: ",
                snappedf(quality, 0.1),
                " | Video: ",
                snappedf(video_quality, 0.1),
                " | Obstacle penalty: ",
                snappedf(obstacle_penalty, 0.1)
            )


func update_bars() -> void:
    if quality >= 85.0:
        bars = 4
    elif quality >= 55.0:
        bars = 3
    elif quality >= 25.0:
        bars = 2
    elif quality > 1.0:
        bars = 1
    else:
        bars = 0


func update_obstacles(
    operator: Node3D,
    drone: Node3D,
    delta: float
) -> void:
    scan_elapsed += delta

    if scan_elapsed >= SCAN_INTERVAL:
        var elapsed := scan_elapsed
        scan_elapsed = 0.0

        var penalty := scan_obstacle(
            operator, drone
        )

        if penalty > 0.0:
            blocked_time += elapsed

            if blocked_time >= OBSTACLE_TOLERANCE:
                target_penalty = penalty
        else:
            blocked_time = 0.0
            target_penalty = 0.0

    var rate := (
        20.0 if target_penalty < obstacle_penalty
        else 5.0
    )

    obstacle_penalty = move_toward(
        obstacle_penalty,
        target_penalty,
        delta * rate
    )


func scan_obstacle(
    operator: Node3D,
    drone: Node3D
) -> float:
    if not drone.is_inside_tree():
        return 0.0

    var origin := (
        operator.global_position
        + Vector3.UP * 1.5
    )

    var destination := drone.global_position

    if origin.distance_squared_to(destination) < 1.0:
        return 0.0

    var query := PhysicsRayQueryParameters3D.create(
        origin, destination
    )

    var excluded: Array[RID] = []

    if operator is CollisionObject3D:
        excluded.append(operator.get_rid())

    if drone is CollisionObject3D:
        excluded.append(drone.get_rid())

    query.exclude = excluded
    query.collide_with_areas = false
    query.collide_with_bodies = true

    var result := (
        drone.get_world_3d()
        .direct_space_state.intersect_ray(query)
    )

    if result.is_empty():
        return 0.0

    var collider = result.get("collider")

    if not is_instance_valid(collider):
        return 0.0

    return classify_obstacle(collider)


func classify_obstacle(collider: Node) -> float:
    var node := collider
    var description := ""

    # Inspect only a few ancestors, never the whole scene.
    for index in range(5):
        if node == null:
            break

        description += str(node.name).to_lower() + " "
        node = node.get_parent()

    for word in [
        "streetlight", "tree", "vegetation",
        "grass", "trafficlight", "traffic_sign",
        "fence", "pole", "npc", "player"
    ]:
        if word in description:
            return 0.0

    for word in ["terrain", "mountain", "hill"]:
        if word in description:
            return 35.0

    for word in ["metal", "industrial", "factory"]:
        if word in description:
            return 20.0

    for word in ["corporate", "corp", "concrete"]:
        if word in description:
            return 10.0

    return 5.0


func configure_test() -> void:
    test_configured = true

    if not OS.is_debug_build():
        return

    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("--test-drone-signal="):
            var value := argument.get_slice("=", 1)

            if value.is_valid_float():
                test_quality = clampf(
                    value.to_float(), 0.0, 100.0
                )

                print(
                    "[DroneRadio] Test signal: ",
                    test_quality
                )
