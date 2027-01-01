extends RefCounted

const MapStyle = preload(
    "res://scripts/navigation/map_style.gd"
)


const RiverLayout = preload(
    "res://scripts/environment/infrastructure/river_layout.gd"
)

const RailwayLayout = preload(
    "res://scripts/environment/railway/railway_layout.gd"
)

var surfaces: Array[Dictionary] = []
var startup_tree: SceneTree
var slice_started: int = 0
var mesh_nodes: Array[Node] = []

func _checkpoint() -> void:
    if startup_tree != null and Time.get_ticks_usec() - slice_started >= 6000:
        await startup_tree.process_frame
        slice_started = Time.get_ticks_usec()


func collect(city: Node3D, tree: SceneTree = null) -> void:
    startup_tree = tree
    slice_started = Time.get_ticks_usec()
    surfaces.clear()
    mesh_nodes = city.find_children("*", "MeshInstance3D", true, false)

    await collect_surfaces("ParkGround", MapStyle.SIDEWALK, 10)
    await collect_surfaces("ParkPath", MapStyle.ROAD, 20)
    await collect_surfaces("FootballField", MapStyle.FOOTBALL_FIELD, 20)
    await collect_surfaces("PedestrianTiles", MapStyle.SIDEWALK, 20)
    await collect_surfaces("ResidentialRoadSurface", MapStyle.ROAD, 20)
    await collect_surfaces("UrbanRoadSurface", MapStyle.ROAD, 30)
    await collect_surfaces("UrbanSidewalkSurface", MapStyle.SIDEWALK, 31)



    await collect_surfaces("UrbanCurvedSidewalk", MapStyle.SIDEWALK, 25)
    await collect_surfaces("UrbanRoundaboutRoad", MapStyle.ROAD, 31)
    await collect_surfaces("UrbanRoundaboutCurb", MapStyle.SIDEWALK, 32)
    await collect_surfaces("UrbanRoundaboutIsland", MapStyle.VEGETATION, 33)

    await collect_surfaces("CurvedRoad_0", MapStyle.ROAD, 30)
    await collect_surfaces("CurvedRoad_1", MapStyle.BRIDGE, 40)
    await collect_surfaces("CurvedRoad_3", MapStyle.ROAD, 30)
    await collect_surfaces("WesternAvenue", MapStyle.AVENUE, 30)
    await collect_surfaces("RailwayOverpassRoad", MapStyle.BRIDGE, 50)

    var terrain := city.get_parent().get_node_or_null("Terrain")

    if terrain != null:
        var half_extent: float = float(terrain.get("terrain_size")) * 0.5
        collect_river(half_extent)
        collect_railway(half_extent)

    collect_bridge(city)
    await collect_buildings(city)
    await _checkpoint()
    collect_substation(city)

    await collect_surfaces("CommercialAsphalt", MapStyle.ASPHALT, 6)
    await collect_surfaces("IndustrialAsphalt", MapStyle.ASPHALT, 6)
    await collect_surfaces("ParkAsphalt", MapStyle.ASPHALT, 6)

    mesh_nodes.clear()
    startup_tree = null
    surfaces.sort_custom(
        func(a: Dictionary, b: Dictionary) -> bool:
            return int(a["layer"]) < int(b["layer"])
    )


func collect_surfaces(
    prefix: String,
    color: Color,
    layer: int
) -> void:
    await _checkpoint()
    for node in mesh_nodes:
        if not is_instance_valid(node):
            continue
        if not String(node.name).begins_with(prefix):
            continue

        var visual := node as MeshInstance3D

        if visual.mesh == null:
            continue

        await _checkpoint()
        var faces := visual.mesh.get_faces()
        var triangles := PackedVector2Array()

        for i in range(0, faces.size() - 2, 3):
            if startup_tree != null and i % 768 == 0:
                await _checkpoint()
            var a := visual.global_transform * faces[i]
            var b := visual.global_transform * faces[i + 1]
            var c := visual.global_transform * faces[i + 2]

            var first := Vector2(a.x, a.z)
            var second := Vector2(b.x, b.z)
            var third := Vector2(c.x, c.z)

            if absf((second - first).cross(third - first)) < 0.0001:
                continue

            triangles.append(first)
            triangles.append(second)
            triangles.append(third)

        if triangles.is_empty():
            continue

        var bounds := Rect2(triangles[0], Vector2.ZERO)

        for point in triangles:
            bounds = bounds.expand(point)

        surfaces.append({
            "name": String(visual.name),
            "triangles": triangles,
            "bounds": bounds,
            "color": color,
            "layer": layer
        })


func add_surface(
    surface_name: String,
    triangles: PackedVector2Array,
    color: Color,
    layer: int
) -> void:
    if triangles.is_empty():
        return

    var bounds := Rect2(triangles[0], Vector2.ZERO)

    for point in triangles:
        bounds = bounds.expand(point)

    surfaces.append({
        "name": surface_name,
        "triangles": triangles,
        "bounds": bounds,
        "color": color,
        "layer": layer
    })


func add_rectangle(
    surface_name: String,
    area: Rect2,
    color: Color,
    layer: int
) -> void:
    var a := area.position
    var b := Vector2(area.end.x, area.position.y)
    var c := Vector2(area.position.x, area.end.y)
    var d := area.end

    add_surface(
        surface_name,
        PackedVector2Array([a, b, c, b, d, c]),
        color,
        layer
    )


func collect_river(half_extent: float) -> void:
    var triangles := PackedVector2Array()
    var z := -half_extent

    while z < half_extent:
        var next_z := minf(z + 4.0, half_extent)

        var center_a := RiverLayout.center_at(z)
        var center_b := RiverLayout.center_at(next_z)

        var width_a := RiverLayout.half_width_at(z)
        var width_b := RiverLayout.half_width_at(next_z)

        var a := Vector2(center_a - width_a, z)
        var b := Vector2(center_a + width_a, z)
        var c := Vector2(center_b - width_b, next_z)
        var d := Vector2(center_b + width_b, next_z)

        triangles.append_array(
            PackedVector2Array([a, b, c, b, d, c])
        )

        z = next_z

    add_surface(
        "RiverChannel",
        triangles,
        MapStyle.RIVER,
        5
    )


func collect_railway(half_extent: float) -> void:
    add_rectangle(
        "RailwayCorridor",
        Rect2(
            Vector2(
                RailwayLayout.CENTER_X
                - RailwayLayout.CORRIDOR_WIDTH * 0.5,
                -half_extent
            ),
            Vector2(
                RailwayLayout.CORRIDOR_WIDTH,
                half_extent * 2.0
            )
        ),
        MapStyle.RAILWAY,
        30
    )

    for track in [-1.0, 1.0]:
        var center_x: float = (
            RailwayLayout.CENTER_X
            + track * RailwayLayout.TRACK_SPACING * 0.5
        )

        for rail in [-1.0, 1.0]:
            var x: float = (
                center_x
                + rail * RailwayLayout.TRACK_GAUGE * 0.5
            )

            add_rectangle(
                "RailwayRail",
                Rect2(
                    Vector2(x - 0.25, -half_extent),
                    Vector2(0.5, half_extent * 2.0)
                ),
                MapStyle.RAIL,
                35
            )


func collect_bridge(city: Node3D) -> void:
    var bridge := city.find_child("RiverBridge", true, false) as Node3D

    if bridge == null:
        return

    var center := Vector2(
        bridge.global_position.x,
        bridge.global_position.z
    )

    add_rectangle(
        "BridgeWestApproach",
        Rect2(center + Vector2(-30.0, -5.0), Vector2(14.0, 10.0)),
        MapStyle.ROAD,
        30
    )

    add_rectangle(
        "BridgeEastApproach",
        Rect2(center + Vector2(16.0, -5.0), Vector2(16.0, 10.0)),
        MapStyle.ROAD,
        30
    )

    add_rectangle(
        "RiverBridge",
        Rect2(
            center - Vector2(
                RiverLayout.BRIDGE_LENGTH * 0.5,
                RiverLayout.BRIDGE_WIDTH * 0.5
            ),
            Vector2(
                RiverLayout.BRIDGE_LENGTH,
                RiverLayout.BRIDGE_WIDTH
            )
        ),
        MapStyle.BRIDGE,
        50
    )


func collect_buildings(city: Node3D) -> void:
    var prefixes := [
        "CityBuildingConcreteBatch",
        "CityResidentialBricksBatch",
        "CityResidentialConcreteBatch",
        "CityIndustrialWallBatch",
        "CityGeometryBatch"
    ]

    var count := 0

    for node in city.find_children(
        "*", "MultiMeshInstance3D", true, false
    ):
        var visual := node as MultiMeshInstance3D
        var accepted := false

        var node_path := String(visual.get_path())

        for prefix in prefixes:
            if node_path.contains(prefix):
                accepted = true
                break

        if not accepted or visual.multimesh == null:
            continue

        print(
            "[WorldMap] Structural batch: ",
            visual.name,
            " | Instances: ",
            visual.multimesh.instance_count
        )

        var batch := visual.multimesh

        if batch.mesh == null:
            continue

        var bounds := batch.mesh.get_aabb()

        for i in range(batch.instance_count):
            if startup_tree != null and i % 64 == 0:
                await _checkpoint()
            var pose := (
                visual.global_transform
                * batch.get_instance_transform(i)
            )

            var width := bounds.size.x * pose.basis.x.length()
            var depth := bounds.size.z * pose.basis.z.length()
            var height := bounds.size.y * pose.basis.y.length()

            if width < 2.0 or depth < 2.0 or height < 1.5:
                continue

            add_building_footprint(pose, bounds)
            count += 1

    print("[WorldMap] Building volumes collected: ", count)


func add_building_footprint(
    pose: Transform3D,
    bounds: AABB
) -> void:
    var points := PackedVector2Array()

    for x in [bounds.position.x, bounds.end.x]:
        for y in [bounds.position.y, bounds.end.y]:
            for z in [bounds.position.z, bounds.end.z]:
                var point := pose * Vector3(x, y, z)
                points.append(Vector2(point.x, point.z))

    var hull := Geometry2D.convex_hull(points)

    if hull.size() < 4:
        return

    var triangles := PackedVector2Array()

    for i in range(1, hull.size() - 2):
        triangles.append(hull[0])
        triangles.append(hull[i])
        triangles.append(hull[i + 1])

    add_surface(
        "BuildingFootprint",
        triangles,
        MapStyle.BUILDING,
        60
    )


func collect_substation(city: Node3D) -> void:
    var station := city.find_child(
        "ElectricalSubstation", true, false
    ) as Node3D

    if station == null:
        return

    var count := 0

    for node in station.find_children(
        "*", "CollisionShape3D", true, false
    ):
        var collision := node as CollisionShape3D
        var shape := collision.shape as BoxShape3D

        if shape == null:
            continue

        var dimensions := shape.size

        var bounds := AABB(
            -dimensions * 0.5,
            dimensions
        )

        if dimensions.y < 0.5:
            if dimensions.x >= 20.0 and dimensions.z >= 20.0:
                add_substation_surface(
                    collision.global_transform,
                    bounds,
                    Color("#555555"),
                    10
                )
                count += 1

            continue

        if dimensions.x < 1.0 or dimensions.z < 1.0:
            continue

        add_building_footprint(
            collision.global_transform,
            bounds
        )

        count += 1

    print("[WorldMap] Substation surfaces collected: ", count)


func add_substation_surface(
    pose: Transform3D,
    bounds: AABB,
    color: Color,
    layer: int
) -> void:
    var points := PackedVector2Array()

    for x in [bounds.position.x, bounds.end.x]:
        for z in [bounds.position.z, bounds.end.z]:
            var point := pose * Vector3(x, 0.0, z)
            points.append(Vector2(point.x, point.z))

    add_surface(
        "ElectricalSubstationGround",
        PackedVector2Array([
            points[0], points[1], points[2],
            points[1], points[3], points[2]
        ]),
        color,
        layer
    )
