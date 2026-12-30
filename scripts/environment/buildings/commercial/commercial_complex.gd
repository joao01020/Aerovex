extends RefCounted

const BankFacade = preload(
    "res://scripts/environment/buildings/commercial/bank_facade.gd"
)

const POSITION := Vector3(-29.5, 0, 29.5)
const BLOCK_CENTER := Vector3(-36.0, 0, 36.0)

const PLAN_SCALE := Vector3.ONE

const FRAME := Color("#b8b9b6")
const DARK := Color("#414b55")
const GLASS := Color("#69899f")

const TOWER_FLOORS := 18
const CURVED_FLOORS := 10
const FLOOR_HEIGHT := 3.0
const CURVE_SEGMENTS := 12

var city: Node3D
var origin: Vector3
var curved_surface := SurfaceTool.new()
var window_surface := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


func generate(owner: Node3D, position_value: Vector3) -> void:
    city = owner
    origin = position_value + (BLOCK_CENTER - POSITION)
    rng.seed = 817293

    curved_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    window_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    box(
        Vector3(0, 1.7, 0),
        Vector3(11.8, 3.0, 10.8),
        DARK,
        true
    )

    create_glass_entrance()
    BankFacade.new().generate(city, origin, PLAN_SCALE)
    create_main_tower()
    create_curved_building()

    finish_surface(curved_surface, FRAME, false)
    finish_surface(window_surface, GLASS, true)

    print(
        "[CommercialComplex] Position: ", origin,
        " | Main floors: ", TOWER_FLOORS,
        " | Curved floors: ", CURVED_FLOORS
    )


func create_main_tower() -> void:
    var center := Vector3(2.2, 0, 1.1)
    var width := 6.6
    var depth := 7.6
    var height := TOWER_FLOORS * FLOOR_HEIGHT

    box(
        center + Vector3(0, 3.2 + height * 0.5, 0),
        Vector3(width, height, depth),
        DARK,
        true
    )

    for floor_index in range(TOWER_FLOORS):
        var y := 3.2 + floor_index * FLOOR_HEIGHT

        box(
            center + Vector3(0, y + 0.12, 0),
            Vector3(width + 0.65, 0.24, depth + 0.65),
            FRAME,
            true
        )

        for side in [-1.0, 1.0]:
            for column in range(4):
                var x := (float(column) - 1.5) * 1.45
                var z := (float(column) - 1.5) * 1.65

                add_window(
                    center + Vector3(
                        x, y + 1.6,
                        side * (depth * 0.5 + 0.04)
                    ),
                    Vector3(1.34, 2.25, 0.07)
                )

                add_window(
                    center + Vector3(
                        side * (width * 0.5 + 0.04),
                        y + 1.6, z
                    ),
                    Vector3(0.07, 2.25, 1.54)
                )

    box(
        center + Vector3(0, height + 3.45, 0),
        Vector3(width + 0.3, 0.5, depth + 0.3),
        DARK,
        true
    )

    city.call(
        "register_rooftop_antenna",
        origin + (center + Vector3(0, height + 4.7, 0)) * PLAN_SCALE,
        FRAME
    )


func create_curved_building() -> void:
    var center := Vector3(-3.1, 0, -1.2)

    for floor_index in range(CURVED_FLOORS):
        var progress := float(floor_index) / float(CURVED_FLOORS - 1)
        var radius_x := lerpf(2.55, 1.45, progress)
        var radius_z := lerpf(3.8, 2.3, progress)
        var y := 3.2 + floor_index * FLOOR_HEIGHT

        var floor_center := center + Vector3(0, y, 0)

        create_ellipse(
            curved_surface,
            floor_center,
            radius_x + 0.25,
            radius_z + 0.25,
            0.24
        )

        create_ellipse(
            window_surface,
            floor_center + Vector3.UP * 0.24,
            radius_x,
            radius_z,
            2.76
        )

        # Simplified elliptical collision.
        var shape := CylinderShape3D.new()
        shape.radius = 1.0
        shape.height = 3.0

        # Use a convex hull matching the curved footprint.
        var points := PackedVector3Array()

        for i in range(CURVE_SEGMENTS):
            var angle := TAU * float(i) / CURVE_SEGMENTS
            var point := Vector3(
                cos(angle) * (radius_x + 0.25),
                0,
                sin(angle) * (radius_z + 0.25)
            )

            points.append(point * PLAN_SCALE)
            points.append((point + Vector3.UP * 3.0) * PLAN_SCALE)

        var hull := ConvexPolygonShape3D.new()
        hull.points = points

        var body := StaticBody3D.new()
        city.add_child(body)
        body.position = origin + floor_center * PLAN_SCALE

        var collision := CollisionShape3D.new()
        collision.shape = hull
        body.add_child(collision)

        for i in range(CURVE_SEGMENTS):
            var angle := TAU * float(i) / CURVE_SEGMENTS

            box(
                floor_center + Vector3(
                    cos(angle) * radius_x,
                    1.55,
                    sin(angle) * radius_z
                ),
                Vector3(0.075, 2.65, 0.075),
                DARK
            )

    create_ellipse(
        curved_surface,
        center + Vector3.UP * (
            3.2 + CURVED_FLOORS * FLOOR_HEIGHT
        ),
        1.7,
        2.55,
        0.35
    )


func create_ellipse(
    surface: SurfaceTool,
    center: Vector3,
    radius_x: float,
    radius_z: float,
    height: float
) -> void:
    for i in range(CURVE_SEGMENTS):
        var angle_a := TAU * float(i) / CURVE_SEGMENTS
        var angle_b := TAU * float(i + 1) / CURVE_SEGMENTS

        var a := center + Vector3(
            cos(angle_a) * radius_x,
            0,
            sin(angle_a) * radius_z
        )

        var b := center + Vector3(
            cos(angle_b) * radius_x,
            0,
            sin(angle_b) * radius_z
        )

        var c := a + Vector3.UP * height
        var d := b + Vector3.UP * height

        triangle(surface, a, c, b)
        triangle(surface, b, c, d)

        triangle(surface, center, a, b)

        triangle(
            surface,
            center + Vector3.UP * height,
            d,
            c
        )


func triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    surface.add_vertex(a * PLAN_SCALE)
    surface.add_vertex(b * PLAN_SCALE)
    surface.add_vertex(c * PLAN_SCALE)


func finish_surface(
    surface: SurfaceTool,
    color: Color,
    glass: bool
) -> void:
    surface.generate_normals()

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.25 if glass else 0.0
    material.roughness = 0.35 if glass else 0.85
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var visual := MeshInstance3D.new()
    visual.name = "ComplexGlass" if glass else "ComplexFacade"
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    city.add_child(visual)
    visual.position = origin


func add_window(
    position_value: Vector3,
    size_value: Vector3
) -> void:
    city.call(
        "create_glass",
        origin + position_value * PLAN_SCALE,
        size_value * PLAN_SCALE,
        GLASS
    )


func box(
    position_value: Vector3,
    size_value: Vector3,
    color: Color,
    collision: bool = false
) -> void:
    city.call(
        "create_box",
        origin + position_value * PLAN_SCALE,
        size_value * PLAN_SCALE,
        color,
        collision
    )


func create_glass_entrance() -> void:
    var front := -5.4

    # Continuous ground-floor glazing.
    add_window(
        Vector3(0, 1.7, front - 0.06),
        Vector3(10.8, 2.8, 0.10)
    )

    # Horizontal aluminum frames.
    for y in [0.32, 2.52, 3.08]:
        box(
            Vector3(0, y, front - 0.13),
            Vector3(10.9, 0.09, 0.12),
            FRAME
        )

    # Vertical facade divisions.
    for x in [-5.4, -3.9, -2.4, -0.95, 0.95, 2.4, 3.9, 5.4]:
        box(
            Vector3(x, 1.7, front - 0.13),
            Vector3(0.075, 2.8, 0.12),
            FRAME
        )

    # Double glass entrance doors.
    for side in [-1.0, 1.0]:
        var x: float = side * 0.475

        entrance_window(
            Vector3(x, 1.4, front - 0.16),
            Vector3(0.88, 2.15, 0.04)
        )

        for edge in [side * 0.44]:
            entrance_box(
                Vector3(x + edge, 1.4, front - 0.19),
                Vector3(0.045, 2.2, 0.08),
                FRAME
            )

        # Stainless steel door handles.
        entrance_box(
            Vector3(side * 0.13, 1.35, front - 0.25),
            Vector3(0.035, 0.55, 0.055),
            FRAME
        )

        for y in [1.12, 1.58]:
            entrance_box(
                Vector3(side * 0.13, y, front - 0.21),
                Vector3(0.035, 0.035, 0.09),
                FRAME
            )

    # Central door separation.
    entrance_box(
        Vector3(0, 1.4, front - 0.19),
        Vector3(0.055, 2.2, 0.09),
        DARK
    )

    # Entrance canopy.
    box(
        Vector3(0, 3.12, front - 0.55),
        Vector3(4.4, 0.14, 1.2),
        FRAME,
        true
    )

    print("[CommercialComplex] Glass entrance generated")



func entrance_position(value: Vector3) -> Vector3:
    return Vector3(
        value.x,
        value.y,
        -5.4 * PLAN_SCALE.z + (value.z + 5.4)
    )


func entrance_box(
    position_value: Vector3,
    size_value: Vector3,
    color: Color,
    collision: bool = false
) -> void:
    city.call(
        "create_box",
        origin + entrance_position(position_value),
        size_value,
        color,
        collision
    )


func entrance_window(
    position_value: Vector3,
    size_value: Vector3
) -> void:
    city.call(
        "create_glass",
        origin + entrance_position(position_value),
        size_value,
        GLASS
    )


static func profile_transforms(
    transforms: Array[Transform3D]
) -> Array[Transform3D]:
    var result: Array[Transform3D] = transforms.duplicate()

    for index in range(result.size()):
        var pose: Transform3D = result[index]
        var relative := pose.origin - BLOCK_CENTER

        if (
            absf(relative.x) <= 13.5
            and absf(relative.z) <= 13.5
        ):
            pose.origin = POSITION + relative / PLAN_SCALE

            pose.basis = (
                Basis.IDENTITY.scaled(Vector3.ONE / PLAN_SCALE)
                * pose.basis
            )

            result[index] = pose

    return result
