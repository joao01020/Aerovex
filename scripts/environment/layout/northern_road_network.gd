extends RefCounted

const RoadGenerator = preload(
    "res://scripts/environment/layout/urban_road_generator.gd"
)

const ROAD_HEIGHT := 0.12
const HEIGHT_TOLERANCE := 0.10

const ROUTES := [
    {
        "name": "NorthMain",
        "width": 9.0,
        "points": [
            Vector2(-134, -98),
            Vector2(-134, -110),
            Vector2(-131, -124),
            Vector2(-128, -140),
            Vector2(-128, -164)
        ]
    },

    {
        "name": "MarketStreet",
        "width": 8.0,
        "points": [
            Vector2(-211, -101),
            Vector2(-190, -102),
            Vector2(-163, -106),
            Vector2(-134, -110)
        ]
    },

    {
        "name": "ResidentialWest",
        "width": 7.0,
        "points": [
            Vector2(-128, -140),
            Vector2(-154, -140),
            Vector2(-180, -143),
            Vector2(-208, -142)
        ]
    },

    {
        "name": "ResidentialEast",
        "width": 7.0,
        "points": [
            Vector2(-131, -124),
            Vector2(-118, -130),
            Vector2(-110, -145)
        ]
    },

    {
        "name": "NorthLocal",
        "width": 6.5,
        "points": [
            Vector2(-180, -143),
            Vector2(-180, -151),
            Vector2(-181, -159)
        ]
    }
]

var sampler = RoadGenerator.new()


func generate(city: Node3D) -> void:
    if city.has_node("NorthernRoadNetwork"):
        return

    var terrain := city.get_parent().get_node_or_null(
        "Terrain"
    ) as Node3D

    if terrain == null:
        push_warning("[NorthernRoads] Terrain unavailable.")
        return

    sampler.terrain_sampler = terrain

    var footprints: Array[PackedVector2Array] = []

    for route in ROUTES:
        var curve: Curve3D = sampler.create_curve(
            PackedVector2Array(route["points"])
        )

        var width: float = route["width"]

        if not validate_curve(curve, width):
            push_warning(
                "[NorthernRoads] Invalid terrain: "
                + str(route["name"])
            )
            return

        var centerline := PackedVector2Array()

        for point in curve.get_baked_points():
            centerline.append(
                Vector2(point.x, point.z)
            )

        var end_type := Geometry2D.END_ROUND

        if (
            "--preview-north-connections" in OS.get_cmdline_user_args()
            and str(route["name"]) in ["NorthMain", "MarketStreet"]
        ):
            end_type = Geometry2D.END_BUTT

        var polygons := Geometry2D.offset_polyline(
            centerline,
            width * 0.5,
            Geometry2D.JOIN_ROUND,
            end_type
        )

        for polygon in polygons:
            merge_footprint(footprints, polygon)

        print(
            "[NorthernRoads] Validated: ",
            route["name"]
        )

    create_surface(city, footprints)

    if (
        "--preview-north-connections" in OS.get_cmdline_user_args()
        and city.has_node("NorthernRoadNetwork")
    ):
        preload(
            "res://scripts/environment/layout/northern_street_finish.gd"
        ).new().generate(
            city,
            footprints,
            ROUTES,
            sampler
        )



func validate_curve(
    curve: Curve3D,
    width: float
) -> bool:
    var length := curve.get_baked_length()
    var steps := maxi(1, ceili(length))

    for index in range(steps + 1):
        var distance := (
            length * float(index) / float(steps)
        )

        var point := curve.sample_baked(distance)

        var previous := curve.sample_baked(
            maxf(0.0, distance - 0.1)
        )

        var next := curve.sample_baked(
            minf(length, distance + 0.1)
        )

        var direction := (next - previous).normalized()
        var normal := Vector3(
            -direction.z, 0.0, direction.x
        )

        for offset in [
            -width * 0.5,
            0.0,
            width * 0.5
        ]:
            var test_point := point + normal * float(offset)

            # Keep away from existing infrastructure.
            if (
                test_point.x < -224.0
                or test_point.x > -100.0
                or test_point.z > -82.0
            ):
                print(
                    "[NorthernRoads] Protected area: ",
                    test_point
                )
                return false

            var height: float = (
                sampler.sample_terrain_mesh_height(
                    test_point.x,
                    test_point.z
                )
            )

            if absf(height) > HEIGHT_TOLERANCE:
                print(
                    "[NorthernRoads] Uneven terrain: ",
                    test_point,
                    " | Height: ",
                    height
                )
                return false

    return true


func merge_footprint(
    footprints: Array[PackedVector2Array],
    polygon: PackedVector2Array
) -> void:
    var result := polygon
    var index := 0

    while index < footprints.size():
        var merged := Geometry2D.merge_polygons(
            footprints[index],
            result
        )

        if merged.size() == 1:
            result = merged[0]
            footprints.remove_at(index)
            index = 0
        else:
            index += 1

    footprints.append(result)


func create_surface(
    city: Node3D,
    footprints: Array[PackedVector2Array]
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var triangle_count := 0

    for polygon in footprints:
        var indices := Geometry2D.triangulate_polygon(
            polygon
        )

        if indices.is_empty():
            push_error("[NorthernRoads] Invalid polygon.")
            return

        for index in indices:
            var point := polygon[index]

            surface.set_normal(Vector3.UP)
            surface.set_uv(point * 0.5)

            surface.add_vertex(
                Vector3(
                    point.x,
                    ROAD_HEIGHT,
                    point.y
                )
            )

        triangle_count += indices.size() / 3

    if triangle_count == 0:
        return

    surface.generate_tangents()

    var material := preload(
        "res://assets/materials/environment/asphalt.tres"
    ).duplicate() as StandardMaterial3D

    material.uv1_scale = Vector3.ONE
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var visual := MeshInstance3D.new()
    visual.name = "NorthernRoadNetwork"
    visual.mesh = surface.commit()
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    city.add_child(visual)

    if "--preview-north-collisions" in OS.get_cmdline_user_args():
        visual.create_trimesh_collision()


    print(
        "[NorthernRoads] Generated routes: ",
        ROUTES.size(),
        " | Triangles: ",
        triangle_count
    )
