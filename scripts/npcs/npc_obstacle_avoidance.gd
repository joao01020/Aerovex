extends RefCounted

const CHECK_INTERVAL: float = 0.20
const LOOK_AHEAD: float = 1.20
const STEP_CLEARANCE: float = 0.32
const DETOUR_DISTANCE: float = 1.8

var elapsed: float = CHECK_INTERVAL
var detour_active: bool = false
var detour_target := Vector3.ZERO
var blocked: bool = false
var preferred_side: float = 0.0
var last_target := Vector3.INF


func get_direction(
    body: CharacterBody3D,
    target: Vector3,
    delta: float
) -> Vector3:

    var direct := target - body.global_position
    direct.y = 0.0

    if direct.length() < 0.01:
        return Vector3.ZERO

    if target != last_target:
        reset()
        last_target = target

    elapsed += delta

    if detour_active:
        var remaining := detour_target - body.global_position
        remaining.y = 0.0

        if remaining.length() < 0.30:
            detour_active = false
            elapsed = CHECK_INTERVAL

    if elapsed >= CHECK_INTERVAL:
        elapsed = 0.0

        if detour_active:
            var offset := detour_target - body.global_position
            offset.y = 0.0

            if not _path_clear(
                body,
                offset.normalized(),
                minf(offset.length(), LOOK_AHEAD)
            ):
                detour_active = false

        if not detour_active:
            blocked = not _path_clear(
                body,
                direct.normalized(),
                minf(direct.length(), LOOK_AHEAD)
            )

            if blocked:
                _choose_detour(body, direct.normalized())

    if detour_active:
        var direction := detour_target - body.global_position
        direction.y = 0.0
        return direction.normalized()

    if blocked:
        return Vector3.ZERO

    return direct.normalized()


func _path_clear(
    body: CharacterBody3D,
    direction: Vector3,
    distance: float
) -> bool:

    if distance < 0.01:
        return true

    var start := body.global_transform
    var motion := direction * distance

    if not body.test_move(start, motion):
        return true

    # Diferenciar paredes de pequenos degraus.
    var lift := Vector3.UP * STEP_CLEARANCE

    if body.test_move(start, lift):
        return false

    start.origin += lift

    return not body.test_move(start, motion)


func _has_ground(
    body: CharacterBody3D,
    position: Vector3
) -> bool:

    var query := PhysicsRayQueryParameters3D.create(
        position + Vector3.UP * 0.65,
        position - Vector3.UP * 0.45
    )

    query.collision_mask = body.collision_mask
    query.exclude = [body.get_rid()]
    query.collide_with_areas = false

    var hit := body.get_world_3d().direct_space_state.intersect_ray(query)

    if hit.is_empty():
        return false

    var normal: Vector3 = hit["normal"]
    var point: Vector3 = hit["position"]

    return (
        normal.dot(Vector3.UP) >= cos(body.floor_max_angle)
        and absf(point.y - body.global_position.y) <= 0.30
    )


func _choose_detour(
    body: CharacterBody3D,
    direct: Vector3
) -> void:

    var best_score: float = -INF
    var best_position := Vector3.ZERO
    var best_side: float = 0.0

    for angle in [35.0, -35.0, 60.0, -60.0, 90.0, -90.0]:

        var direction := direct.rotated(
            Vector3.UP,
            deg_to_rad(float(angle))
        )

        if not _path_clear(body, direction, DETOUR_DISTANCE):
            continue

        var candidate := (
            body.global_position
            + direction * DETOUR_DISTANCE
        )

        if not _has_ground(body, candidate):
            continue

        if not _has_ground(
            body,
            body.global_position + direction * 0.9
        ):
            continue

        var side := signf(float(angle))
        var score := direction.dot(direct)

        # Evitar alternar esquerda e direita constantemente.
        if side == preferred_side:
            score += 0.35

        if score > best_score:
            best_score = score
            best_position = candidate
            best_side = side

    if best_score == -INF:
        blocked = true
        return

    detour_target = best_position
    preferred_side = best_side
    detour_active = true
    blocked = false

    if "--test-lorena-walk" in OS.get_cmdline_user_args():
        print(
            "[NPC Avoidance] ", body.name,
            " detour=", detour_target
        )


func reset() -> void:
    elapsed = CHECK_INTERVAL
    detour_active = false
    blocked = false
    preferred_side = 0.0
