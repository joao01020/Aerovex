extends RefCounted

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const DECK_DEPTH := 1.15
const PIER_SPACING := 16.0

var root: Node3D
var terrain: Node3D


func generate(
    parent: Node3D,
    terrain_node: Node3D,
    points: Array[Vector3],
    distances: Array[float]
) -> void:
    terrain = terrain_node

    root = Node3D.new()
    root.name = "ViaductStructure"
    parent.add_child(root)

    create_deck(points, distances)
    create_supports(points, distances)

    print("[Viaduct] Continuous concrete structure generated")


func get_side(
    points: Array[Vector3],
    index: int
) -> Vector3:
    var previous := points[maxi(index - 1, 0)]
    var next := points[mini(index + 1, points.size() - 1)]

    var direction := next - previous
    direction.y = 0.0

    return direction.normalized().cross(Vector3.UP)


func create_deck(
    points: Array[Vector3],
    distances: Array[float]
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var profile := PackedVector2Array([
        Vector2(-4.25, -0.025),
        Vector2(-4.25, -0.35),
        Vector2(-2.65, -DECK_DEPTH),
        Vector2(2.65, -DECK_DEPTH),
        Vector2(4.25, -0.35),
        Vector2(4.25, -0.025)
    ])

    for i in range(points.size() - 1):
        var side_a := get_side(points, i)
        var side_b := get_side(points, i + 1)

        for j in range(profile.size()):
            var k := (j + 1) % profile.size()

            var a := profile_vertex(
                points[i], side_a, profile[j]
            )

            var b := profile_vertex(
                points[i], side_a, profile[k]
            )

            var c := profile_vertex(
                points[i + 1], side_b, profile[j]
            )

            var d := profile_vertex(
                points[i + 1], side_b, profile[k]
            )

            var outward := (
                (a + b) * 0.5
                - points[i]
                + Vector3.UP * 0.5
            )

            add_quad(
                surface,
                a, b, c, d,
                outward
            )

    for index in [0, points.size() - 1]:
        var side := get_side(points, index)

        var direction: Vector3

        if index == 0:
            direction = points[0] - points[1]
        else:
            direction = points[index] - points[index - 1]

        var center := points[index] - Vector3.UP * 0.5

        for j in range(profile.size()):
            var k := (j + 1) % profile.size()

            add_triangle(
                surface,
                center,
                profile_vertex(points[index], side, profile[j]),
                profile_vertex(points[index], side, profile[k]),
                direction
            )

    surface.generate_normals()

    var visual := MeshInstance3D.new()
    visual.name = "ContinuousConcreteDeck"
    visual.mesh = surface.commit()
    visual.material_override = CONCRETE
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)
    visual.create_trimesh_collision()


func profile_vertex(
    center: Vector3,
    side: Vector3,
    profile: Vector2
) -> Vector3:
    return center \
        + side * profile.x \
        + Vector3.UP * profile.y


func add_quad(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    d: Vector3,
    outward: Vector3
) -> void:
    add_triangle(surface, a, b, c, outward)
    add_triangle(surface, b, d, c, outward)


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    outward: Vector3
) -> void:
    var normal := (c - a).cross(b - a)

    if normal.length_squared() < 0.000001:
        return

    var vertices: Array[Vector3] = [a, b, c]

    if normal.dot(outward) < 0.0:
        vertices = [a, c, b]

    for vertex in vertices:
        surface.set_uv(
            Vector2(vertex.x + vertex.z, vertex.y) * 0.5
        )
        surface.add_vertex(vertex)


func create_supports(
    points: Array[Vector3],
    distances: Array[float]
) -> void:
    var last_support := -PIER_SPACING
    var support_count := 0

    for i in range(1, points.size() - 1):
        if distances[i] - last_support < PIER_SPACING:
            continue

        var point := points[i]

        var ground := float(
            terrain.call("get_height", point.x, point.z)
        )

        var cap_top := point.y - DECK_DEPTH + 0.25
        var cap_bottom := cap_top - 0.65
        var bottom := ground - 0.80
        var height := cap_bottom - bottom

        if cap_bottom - ground < 0.60:
            continue

        var direction := points[i + 1] - points[i - 1]
        direction.y = 0.0

        var basis := Basis.looking_at(
            direction.normalized(),
            Vector3.UP
        )

        add_box(
            Vector3(point.x, bottom + height * 0.5, point.z),
            Vector3(1.8, height + 0.10, 2.2),
            basis
        )

        add_box(
            Vector3(point.x, cap_top - 0.325, point.z),
            Vector3(5.0, 0.65, 2.0),
            basis
        )

        add_box(
            Vector3(point.x, ground - 0.40, point.z),
            Vector3(3.8, 0.80, 3.8),
            Basis.IDENTITY
        )

        last_support = distances[i]
        support_count += 1

    print("[Viaduct] Structural supports: ", support_count)


func add_box(
    position: Vector3,
    size: Vector3,
    basis: Basis
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = CONCRETE
    visual.transform = Transform3D(basis, position)
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    var body := StaticBody3D.new()
    visual.add_child(body)

    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)
