extends RefCounted

const RoadLayout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const HEIGHT := 0.025
const BASE_HEIGHT := 0.002
const BEVEL := 0.06

var paths: Array[Dictionary] = []

var skipped := 0


func register_entrance(
    origin: Vector3,
    base: Vector3,
    size_value: Vector3,
    fenced: bool
) -> void:
    var variation := posmod(
        hash(Vector3i(
            roundi(origin.x * 10.0),
            roundi(origin.z * 10.0),
            2026
        )),
        100
    )

    # Preserve natural yards in approximately 40 percent
    # of unfenced houses.
    if not fenced and variation >= 60:
        skipped += 1
        return

    var door := Vector2(
        base.x,
        base.z - size_value.z * 0.5 - 0.06
    )

    # Actual fence entrance, when a fence exists.
    var entrance := Vector2(
        base.x,
        origin.z - 5.5
    )

    # Houses without fences receive a short front access.
    if not fenced:
        entrance.y = maxf(
            entrance.y,
            door.y - 2.4
        )

    var length := door.y - entrance.y

    if length < 0.30:
        skipped += 1
        return

    var width := 1.05 if fenced else 0.95

    if not fenced and variation < 20:
        width = 1.20

    if not is_clear(entrance, door, width):
        skipped += 1
        return

    paths.append({
        "origin": origin,
        "entrance": entrance,
        "door": door,
        "width": width,
        "segmented": not fenced and variation >= 35
    })


func is_clear(
    entrance: Vector2,
    door: Vector2,
    width: float
) -> bool:
    var steps := maxi(
        1,
        ceili(entrance.distance_to(door) / 0.25)
    )

    for i in range(steps + 1):
        var point := entrance.lerp(
            door,
            float(i) / float(steps)
        )

        for side in [-1.0, 0.0, 1.0]:
            var test_point := point + Vector2(
                width * 0.5 * float(side),
                0.0
            )

            if (
                test_point.x < 22.0
                or test_point.x > 86.0
                or absf(test_point.y) > 50.0
            ):
                return false

            var position := Vector3(
                test_point.x,
                0.0,
                test_point.y
            )

            # Keep existing roads and sidewalks unobstructed.
            if RoadLayout.distance_to_road(position) < 6.0:
                return false

    return true


func build(city: Node3D) -> void:
    if paths.is_empty():
        print("[ResidentialWalkways] No eligible paths.")
        return

    if city.has_node("UrbanSidewalkSurface_ResidentialWalkways"):
        return

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var slab_count := 0

    for path in paths:
        var start: Vector2 = path["entrance"]
        var finish: Vector2 = path["door"]
        var width: float = path["width"]

        if bool(path["segmented"]):
            var length := finish.y - start.y
            var pieces := maxi(
                1,
                ceili(length / 0.65)
            )

            var step := length / float(pieces)

            for i in range(pieces):
                var z0 := start.y + step * float(i)
                var z1 := start.y + step * float(i + 1)

                if i > 0:
                    z0 += 0.035

                if i < pieces - 1:
                    z1 -= 0.035

                add_slab(
                    surface,
                    start.x,
                    z0,
                    z1,
                    width
                )

                slab_count += 1

        else:
            add_slab(
                surface,
                start.x,
                start.y,
                finish.y,
                width
            )

            slab_count += 1

        print(
            "[ResidentialWalkways] House: ",
            path["origin"],
            " | Segmented: ",
            path["segmented"]
        )

    surface.generate_tangents()

    var material := CONCRETE.duplicate() as Material

    if material is StandardMaterial3D:
        material.uv1_scale = Vector3.ONE

    var visual := MeshInstance3D.new()

    visual.name = "UrbanSidewalkSurface_ResidentialWalkways"
    visual.mesh = surface.commit()
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    city.add_child(visual)

    # A single static collision for all residential paths.
    visual.create_trimesh_collision()

    print(
        "[ResidentialWalkways] Paths: ",
        paths.size(),
        " | Slabs: ", slab_count,
        " | Preserved yards: ", skipped
    )

    paths.clear()


func add_slab(
    surface: SurfaceTool,
    center_x: float,
    z0: float,
    z1: float,
    width: float
) -> void:
    var left := center_x - width * 0.5
    var right := center_x + width * 0.5

    var bevel := minf(
        BEVEL,
        (z1 - z0) * 0.20
    )

    var outer := [
        Vector3(left, BASE_HEIGHT, z0),
        Vector3(right, BASE_HEIGHT, z0),
        Vector3(right, BASE_HEIGHT, z1),
        Vector3(left, BASE_HEIGHT, z1)
    ]

    var top := [
        Vector3(left + bevel, HEIGHT, z0 + bevel),
        Vector3(right - bevel, HEIGHT, z0 + bevel),
        Vector3(right - bevel, HEIGHT, z1 - bevel),
        Vector3(left + bevel, HEIGHT, z1 - bevel)
    ]

    add_quad(
        surface,
        top[0], top[1], top[2], top[3]
    )

    # Smooth edges instead of abrupt steps.
    for i in range(4):
        var j := (i + 1) % 4

        add_quad(
            surface,
            outer[i], outer[j],
            top[j], top[i]
        )


func add_triangle(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3
) -> void:
    var normal := (c - a).cross(b - a)

    if normal.length_squared() < 0.00000001:
        return

    if normal.y < 0.0:
        var temporary := b
        b = c
        c = temporary
        normal = -normal

    normal = normal.normalized()

    for point in [a, b, c]:
        surface.set_normal(normal)
        surface.set_uv(
            Vector2(point.x, point.z) * 0.5
        )
        surface.add_vertex(point)


func add_quad(
    surface: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    d: Vector3
) -> void:
    add_triangle(surface, a, b, c)
    add_triangle(surface, a, c, d)
