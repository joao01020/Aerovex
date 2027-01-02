extends RefCounted

const MIN_STEP_HEIGHT: float = 0.015
const STEP_CLEARANCE: float = 0.025


static func try_step(
    body: CharacterBody3D,
    delta: float,
    max_height: float = 0.30
) -> bool:

    if not body.is_on_floor():
        return false

    var horizontal := Vector3(
        body.velocity.x,
        0.0,
        body.velocity.z
    )

    if horizontal.length() < 0.05:
        return false

    var direction := horizontal.normalized()
    var start := body.global_transform
    var motion := horizontal * delta

    # Verificar obstaculo imediato.
    if not body.test_move(start, motion):
        return false

    var lift := Vector3.UP * (
        max_height + STEP_CLEARANCE
    )

    # Verificar espaco acima do personagem.
    if body.test_move(start, lift):
        return false

    var raised := start
    raised.origin += lift

    # Procurar uma superficie valida a frente.
    for distance in [0.08, 0.15, 0.25, 0.40]:

        var forward := direction * float(distance)

        if body.test_move(raised, forward):
            continue

        var advanced := raised
        advanced.origin += forward

        var collision := KinematicCollision3D.new()

        if not body.test_move(
            advanced,
            Vector3.DOWN * (max_height + 0.15),
            collision
        ):
            continue

        var normal := collision.get_normal()

        if normal.dot(Vector3.UP) < cos(body.floor_max_angle):
            continue

        var landing := advanced.origin + collision.get_travel()
        var height := landing.y - start.origin.y

        if height < MIN_STEP_HEIGHT:
            continue

        if height > max_height:
            continue

        var rise := Vector3.UP * (
            height + STEP_CLEARANCE
        )

        if body.test_move(start, rise):
            continue

        var lifted := start
        lifted.origin += rise

        if body.test_move(lifted, motion):
            continue

        if body.name == &"GoldenRetriever":
            # Utilizar a superficie de apoio ja validada.
            body.global_position = (
                landing + Vector3.UP * 0.003
            )
        else:
            body.global_position += rise

        body.velocity.y = 0.0

        print(
            "[StepClimber] ", body.name,
            " climbed ", height, " m"
        )

        return true

    return false
