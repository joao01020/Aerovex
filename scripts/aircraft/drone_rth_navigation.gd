extends RefCounted

const SAMPLE_INTERVAL := 0.2
const SENSOR_RADIUS := 0.85

var enabled := false
var profiling := false

var elapsed := SAMPLE_INTERVAL
var cached_direction := Vector3.ZERO
var avoiding := false

var shape := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
    shape.radius = SENSOR_RADIUS

    query.shape = shape
    query.collide_with_bodies = true
    query.collide_with_areas = false
    query.margin = 0.1


func reset() -> void:
    elapsed = SAMPLE_INTERVAL
    cached_direction = Vector3.ZERO
    avoiding = false


func clearance(
    drone: RigidBody3D,
    direction: Vector3,
    distance: float
) -> float:
    if direction.length_squared() < 0.001:
        return 0.0

    query.transform = Transform3D(
        Basis.IDENTITY,
        drone.global_position
    )

    query.motion = direction.normalized() * distance
    query.collision_mask = drone.collision_mask
    query.exclude = [drone.get_rid()]

    var result := (
        drone.get_world_3d()
        .direct_space_state.cast_motion(query)
    )

    if result.size() < 2:
        return 0.0

    return result[0] * distance


func steer(
    drone: RigidBody3D,
    requested: Vector3,
    delta: float
) -> Vector3:
    if not enabled:
        return requested

    if requested.length_squared() < 0.001:
        reset()
        return Vector3.ZERO

    elapsed += delta

    if elapsed < SAMPLE_INTERVAL:
        return cached_direction

    elapsed = 0.0

    var direction := requested.normalized()

    var speed := drone.linear_velocity.length()

    var distance := clampf(
        speed * 0.8 + speed * speed / 12.0 + 5.0,
        12.0,
        80.0
    )

    var forward_clearance := clearance(
        drone, direction, distance
    )

    var previous := avoiding

    if forward_clearance >= distance * 0.98:
        cached_direction = requested
        avoiding = false

    else:
        avoiding = true
        cached_direction = Vector3.ZERO

        var best_score := -INF

        for angle in [-35.0, 35.0, -70.0, 70.0, -100.0, 100.0]:
            var candidate := direction.rotated(
                Vector3.UP,
                deg_to_rad(angle)
            )

            var free := clearance(
                drone,
                candidate,
                distance
            )

            if free < distance * 0.85:
                continue

            var score := (
                free + candidate.dot(direction) * 10.0
            )

            if score > best_score:
                best_score = score

                cached_direction = (
                    candidate * requested.length() * 0.35
                )

    if profiling and previous != avoiding:
        print(
            "[RTHNavigation] Avoiding: ",
            avoiding,
            " | Clearance: ",
            snappedf(forward_clearance, 0.1)
        )

    return cached_direction


func vertical_clear(
    drone: RigidBody3D,
    direction: float,
    distance: float
) -> bool:
    return clearance(
        drone,
        Vector3.UP * signf(direction),
        distance
    ) >= distance * 0.95
