extends RefCounted

const SIDES := 6

var residence: Node3D
var black_surface: SurfaceTool
var blue_surface: SurfaceTool


func generate(owner: Node3D, computer: Vector3) -> void:
    residence = owner

    black_surface = SurfaceTool.new()
    black_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    blue_surface = SurfaceTool.new()
    blue_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var primary := computer + Vector3(0, 1.32, -0.25)
    var secondary := computer + Vector3(-0.89, 1.32, -0.20)
    var cabinet := computer + Vector3(1, 1.17, -0.1)
    var router := computer + Vector3(0.65, 0.935, -0.29)

    # Primary monitor HDMI.
    add_cable(black_surface, [
        primary + Vector3(0.12, -0.10, -0.05),
        primary + Vector3(0.12, -0.16, -0.10),
        computer + Vector3(0.20, 0.925, -0.41),
        computer + Vector3(0.85, 0.925, -0.41),
        cabinet + Vector3(-0.05, 0.04, -0.30),
        cabinet + Vector3(-0.05, 0.04, -0.23)
    ], 0.004)

    # Secondary monitor HDMI.
    add_cable(black_surface, [
        secondary + Vector3(0.10, -0.10, -0.066),
        secondary + Vector3(0.10, -0.18, -0.12),
        computer + Vector3(-0.70, 0.93, -0.40),
        computer + Vector3(0.50, 0.93, -0.43),
        cabinet + Vector3(0.04, 0.08, -0.30),
        cabinet + Vector3(0.04, 0.08, -0.23)
    ], 0.004)

    # Keyboard USB.
    add_cable(black_surface, [
        computer + Vector3(0, 0.94, 0.105),
        computer + Vector3(0.05, 0.925, 0.03),
        computer + Vector3(0.27, 0.925, -0.10),
        computer + Vector3(0.35, 0.925, -0.40),
        computer + Vector3(0.90, 0.94, -0.41),
        cabinet + Vector3(-0.06, -0.03, -0.23)
    ], 0.0028)

    # Mouse USB extension.
    add_cable(black_surface, [
        computer + Vector3(1.0, 0.925, -0.33),
        computer + Vector3(1.0, 0.94, -0.40),
        cabinet + Vector3(-0.015, -0.03, -0.30),
        cabinet + Vector3(-0.015, -0.03, -0.23)
    ], 0.0025)

    # Ethernet connection.
    add_cable(blue_surface, [
        router + Vector3(-0.065, 0, -0.082),
        router + Vector3(-0.065, 0, -0.12),
        computer + Vector3(0.65, 0.925, -0.43),
        computer + Vector3(0.90, 0.94, -0.43),
        cabinet + Vector3(0.045, -0.09, -0.30),
        cabinet + Vector3(0.045, -0.09, -0.23)
    ], 0.004)

    # Monitor power cables.
    for monitor in [primary, secondary]:
        var point: Vector3 = monitor

        add_cable(black_surface, [
            point + Vector3(-0.12, -0.10, -0.06),
            point + Vector3(-0.12, -0.18, -0.12),
            Vector3(point.x - 0.12, computer.y + 0.925,
                computer.z - 0.43),
            Vector3(point.x - 0.12, computer.y + 0.88,
                computer.z - 0.48),
            Vector3(point.x - 0.12, computer.y + 0.12,
                computer.z - 0.48)
        ], 0.004)

    # Router power cable.
    add_cable(black_surface, [
        router + Vector3(0.09, 0, -0.077),
        router + Vector3(0.09, -0.01, -0.12),
        computer + Vector3(0.76, 0.88, -0.48),
        computer + Vector3(0.76, 0.12, -0.48)
    ], 0.0025)

    # Cabinet power cable.
    add_cable(black_surface, [
        cabinet + Vector3(0, -0.19, -0.23),
        cabinet + Vector3(0, -0.19, -0.31),
        computer + Vector3(1.0, 0.88, -0.48),
        computer + Vector3(1.0, 0.12, -0.48)
    ], 0.005)

    create_rear_panel(cabinet)

    finish_surface(
        black_surface, "WorkstationBlackCables",
        Color("#25282b")
    )

    finish_surface(
        blue_surface, "WorkstationEthernetCable",
        Color("#315f91")
    )

    print("[WorkstationCables] Static cables generated")


func add_cable(
    surface: SurfaceTool,
    points: Array[Vector3],
    radius: float
) -> void:
    var curve := Curve3D.new()
    curve.bake_interval = 0.025

    for i in range(points.size()):
        var previous := points[maxi(i - 1, 0)]
        var following := points[mini(i + 1, points.size() - 1)]
        var tangent := (following - previous) * 0.12

        curve.add_point(points[i], -tangent, tangent)

    var samples := curve.get_baked_points()

    for i in range(samples.size() - 1):
        var a := samples[i]
        var b := samples[i + 1]

        if a.distance_squared_to(b) < 0.00000001:
            continue

        var direction := (b - a).normalized()
        var reference := Vector3.UP

        if absf(direction.dot(reference)) > 0.95:
            reference = Vector3.RIGHT

        var right := direction.cross(reference).normalized()
        var up := direction.cross(right).normalized()

        for side in range(SIDES):
            var angle_a := TAU * float(side) / float(SIDES)
            var angle_b := TAU * float(side + 1) / float(SIDES)

            var offset_a := (
                right * cos(angle_a) + up * sin(angle_a)
            ) * radius

            var offset_b := (
                right * cos(angle_b) + up * sin(angle_b)
            ) * radius

            surface.add_vertex(a + offset_a)
            surface.add_vertex(b + offset_a)
            surface.add_vertex(a + offset_b)

            surface.add_vertex(a + offset_b)
            surface.add_vertex(b + offset_a)
            surface.add_vertex(b + offset_b)


func create_rear_panel(origin: Vector3) -> void:
    residence.box(
        "ComputerRearPanel",
        origin + Vector3(0, 0, -0.229),
        Vector3(0.21, 0.46, 0.008),
        Color("#555b60"), false
    )

    for offset in [
        Vector3(-0.05, 0.04, -0.237),
        Vector3(0.04, 0.08, -0.237),
        Vector3(-0.06, -0.03, -0.237),
        Vector3(-0.015, -0.03, -0.237),
        Vector3(0.045, -0.09, -0.237),
        Vector3(0, -0.19, -0.237)
    ]:
        residence.box(
            "CableConnector",
            origin + offset,
            Vector3(0.025, 0.018, 0.025),
            Color("#202327"), false
        )


func finish_surface(
    surface: SurfaceTool,
    object_name: String,
    color: Color
) -> void:
    surface.generate_normals()

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.9
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var visual := MeshInstance3D.new()
    visual.name = object_name
    visual.mesh = surface.commit()
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    residence.add_child(visual)
