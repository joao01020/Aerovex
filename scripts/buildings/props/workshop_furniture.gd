extends RefCounted

const METAL := Color("#555d63")
const BLACK := Color("#25292c")
const FABRIC := Color("#383c40")
const STEEL := Color("#a5aaae")
const BOARD := Color("#806b53")
const RED := Color("#a43b32")
const BLUE := Color("#345b83")
const YELLOW := Color("#c3a044")

var residence: Node3D
var batches: Dictionary = {}


func generate(
    owner: Node3D,
    computer: Vector3,
    workbench: Vector3
) -> void:
    residence = owner

    create_tool_panel(Vector3(3.0, 1.85, -3.75))

    create_chair(
        computer + Vector3(0, 0.1, 1.15),
        true
    )

    create_chair(
        workbench + Vector3(0, 0.1, 1.25),
        false
    )

    create_batches()

    print("[WorkshopFurniture] Tool panel and two chairs generated")


func part(
    position_value: Vector3,
    dimensions: Vector3,
    color: Color,
    angle: float = 0.0
) -> void:
    if not batches.has(color):
        batches[color] = []

    var basis := Basis(Vector3.BACK, angle)
    basis = basis.scaled_local(dimensions)

    batches[color].append(
        Transform3D(basis, position_value)
    )


func create_tool_panel(origin: Vector3) -> void:
    part(origin, Vector3(1.6, 0.85, 0.08), BOARD)

    for side in [-1.0, 1.0]:
        part(
            origin + Vector3(side * 0.79, 0, 0.05),
            Vector3(0.035, 0.85, 0.035),
            BLACK
        )

        part(
            origin + Vector3(0, side * 0.41, 0.05),
            Vector3(1.6, 0.035, 0.035),
            BLACK
        )

    for row in range(9):
        for column in range(19):
            part(
                origin + Vector3(
                    -0.72 + column * 0.08,
                    -0.32 + row * 0.08,
                    0.042
                ),
                Vector3(0.013, 0.013, 0.004),
                BLACK
            )

    # Screwdrivers.
    var colors: Array[Color] = [RED, BLUE, YELLOW, BLACK]

    for i in range(4):
        var p := origin + Vector3(
            -0.61 + i * 0.14, 0.14, 0.085
        )

        part(p, Vector3(0.045, 0.12, 0.045), colors[i])

        part(
            p + Vector3(0, -0.12, 0),
            Vector3(0.012, 0.14, 0.012),
            STEEL
        )

    # Open-ended wrenches.
    for i in range(3):
        var length := 0.19 + i * 0.055
        var p := origin + Vector3(
            0.10 + i * 0.18, 0.10, 0.08
        )

        part(p, Vector3(0.027, length, 0.018), STEEL)

        for side in [-1.0, 1.0]:
            part(
                p + Vector3(
                    side * 0.025,
                    length * 0.5,
                    0
                ),
                Vector3(0.023, 0.065, 0.018),
                STEEL,
                side * -0.35
            )

    # Pliers and wire cutters.
    for i in range(2):
        var p := origin + Vector3(
            -0.35 + i * 0.33, -0.21, 0.09
        )

        part(p, Vector3(0.07, 0.06, 0.035), STEEL)

        for side in [-1.0, 1.0]:
            part(
                p + Vector3(side * 0.036, -0.065, 0),
                Vector3(0.035, 0.13, 0.035),
                RED if i == 0 else BLUE,
                side * 0.38
            )

            part(
                p + Vector3(side * 0.015, 0.055, 0),
                Vector3(0.025, 0.075, 0.025),
                STEEL,
                side * -0.12
            )

    # Small precision tool shelf.
    part(
        origin + Vector3(0.49, -0.28, 0.10),
        Vector3(0.36, 0.035, 0.15),
        BLACK
    )

    for i in range(5):
        var p := origin + Vector3(
            0.37 + i * 0.055, -0.20, 0.12
        )

        part(p, Vector3(0.022, 0.12, 0.022), YELLOW)

        part(
            p + Vector3(0, 0.085, 0),
            Vector3(0.008, 0.055, 0.008),
            STEEL
        )


func create_chair(origin: Vector3, swivel: bool) -> void:
    # Seat.
    part(
        origin + Vector3(0, 0.45, 0),
        Vector3(0.48, 0.09, 0.46),
        FABRIC
    )

    # Backrest.
    part(
        origin + Vector3(0, 0.77, 0.22),
        Vector3(0.44, 0.36, 0.075),
        FABRIC
    )

    for side in [-1.0, 1.0]:
        part(
            origin + Vector3(side * 0.15, 0.59, 0.22),
            Vector3(0.035, 0.32, 0.035),
            METAL
        )

    if swivel:
        part(
            origin + Vector3(0, 0.24, 0),
            Vector3(0.07, 0.36, 0.07),
            METAL
        )

        for i in range(5):
            var angle := TAU * float(i) / 5.0
            var direction := Vector3(
                cos(angle), 0, sin(angle)
            )

            var transform_value := Transform3D(
                Basis(Vector3.UP, -angle).scaled_local(
                    Vector3(0.28, 0.035, 0.045)
                ),
                origin + direction * 0.14 +
                    Vector3.UP * 0.065
            )

            if not batches.has(METAL):
                batches[METAL] = []

            batches[METAL].append(transform_value)

            part(
                origin + direction * 0.27 +
                    Vector3.UP * 0.035,
                Vector3(0.06, 0.07, 0.045),
                BLACK
            )
    else:
        for x in [-0.19, 0.19]:
            for z in [-0.17, 0.17]:
                part(
                    origin + Vector3(x, 0.205, z),
                    Vector3(0.035, 0.41, 0.035),
                    METAL
                )

    create_chair_collision(origin)


func create_chair_collision(origin: Vector3) -> void:
    var body := StaticBody3D.new()
    body.name = "ChairCollision"
    body.position = origin

    var seat := CollisionShape3D.new()
    var seat_shape := BoxShape3D.new()

    seat_shape.size = Vector3(0.48, 0.49, 0.46)
    seat.shape = seat_shape
    seat.position.y = 0.245
    body.add_child(seat)

    var back := CollisionShape3D.new()
    var back_shape := BoxShape3D.new()

    back_shape.size = Vector3(0.44, 0.46, 0.075)
    back.shape = back_shape
    back.position = Vector3(0, 0.72, 0.22)
    body.add_child(back)

    residence.add_child(body, true)


func create_batches() -> void:
    for color in batches:
        var transforms: Array = batches[color]

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = residence.get_material(color)

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = transforms.size()

        for i in range(transforms.size()):
            multimesh.set_instance_transform(i, transforms[i])

        var visual := MultiMeshInstance3D.new()
        visual.name = "WorkshopFurnitureBatch"
        visual.multimesh = multimesh
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        residence.add_child(visual, true)

    print("[WorkshopFurniture] Material batches: ", batches.size())
