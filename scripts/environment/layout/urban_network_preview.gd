extends RefCounted

const RoadLayout = preload(
    "res://scripts/environment/infrastructure/road_layout.gd"
)

const RoadGenerator = preload(
    "res://scripts/environment/layout/urban_road_generator.gd"
)

const SAMPLE_DISTANCE := 1.0
const PROTECTION_DISTANCE := 14.0

const ROUTES := [
    # Northern district - main street.
    {
        "name": "NorthMain",
        "width": 6.5,
        "points": [
            Vector2(-237, -95),
            Vector2(-215, -94),
            Vector2(-190, -88),
            Vector2(-165, -89),
            Vector2(-149, -91),
            Vector2(-125, -90),
            Vector2(-110, -75),
            Vector2(-102, -55)
        ]
    },

    # Northern residential access.
    {
        "name": "NorthResidential",
        "width": 5.5,
        "points": [
            Vector2(-190, -88),
            Vector2(-187, -98),
            Vector2(-190, -109)
        ]
    },

    {
        "name": "NorthCommercial",
        "width": 5.5,
        "points": [
            Vector2(-149, -91),
            Vector2(-148, -81),
            Vector2(-156, -69)
        ]
    },

    # Intermediate district.
    {
        "name": "CentralNeighborhood",
        "width": 6.5,
        "points": [
            Vector2(-195, 20),
            Vector2(-201, 33),
            Vector2(-194, 41),
            Vector2(-174, 45),
            Vector2(-158, 44),
            Vector2(-141, 36),
            Vector2(-119, 37)
        ]
    },

    {
        "name": "CentralResidential",
        "width": 5.5,
        "points": [
            Vector2(-174, 45),
            Vector2(-178, 52),
            Vector2(-176, 61)
        ]
    },

    # Hillside neighborhood.
    {
        "name": "HillsideMain",
        "width": 6.0,
        "points": [
            Vector2(-108, 55),
            Vector2(-97, 65),
            Vector2(-103, 80),
            Vector2(-113, 91),
            Vector2(-124, 99),
            Vector2(-138, 106),
            Vector2(-149, 102)
        ]
    },

    {
        "name": "HillsideResidential",
        "width": 5.0,
        "points": [
            Vector2(-124, 99),
            Vector2(-119, 109),
            Vector2(-105, 115)
        ]
    }
]

var protected_samples := PackedVector3Array()
var sampler = RoadGenerator.new()


func generate(city: Node3D) -> void:
    if city.has_node("UrbanNetworkPreview"):
        return

    var terrain := city.get_parent().get_node_or_null(
        "Terrain"
    ) as Node3D

    if terrain == null:
        push_warning("[UrbanPreview] Terrain unavailable.")
        return

    sampler.terrain_sampler = terrain

    for index in range(RoadLayout.ROUTES.size()):
        var curve := RoadLayout.create_curve(index)

        protected_samples.append_array(
            curve.get_baked_points()
        )

    var root := Node3D.new()
    root.name = "UrbanNetworkPreview"
    city.add_child(root)

    for route in ROUTES:
        generate_route(root, route)

    print(
        "[UrbanPreview] Proposed routes: ",
        ROUTES.size()
    )


func is_protected(point: Vector3) -> bool:
    # Existing urban core and western avenue.
    if point.x >= -91.0 or point.x <= -230.0:
        return true

    var position := Vector2(point.x, point.z)

    # Preserve every existing external road.
    for sample in protected_samples:
        var existing := Vector2(sample.x, sample.z)

        if position.distance_to(existing) < PROTECTION_DISTANCE:
            return true

    return false


func generate_route(
    parent: Node3D,
    route: Dictionary
) -> void:
    var points := PackedVector2Array(route["points"])
    var curve: Curve3D = sampler.create_curve(points)
    var width: float = route["width"]

    create_strip(
        parent,
        curve,
        width + 3.6,
        0.38,
        Color("#a5a7a0"),
        str(route["name"]) + "_Sidewalk"
    )

    create_strip(
        parent,
        curve,
        width,
        0.40,
        Color("#454b50"),
        str(route["name"]) + "_Road"
    )


func create_strip(
    parent: Node3D,
    curve: Curve3D,
    width: float,
    height: float,
    color: Color,
    surface_name: String
) -> void:
    var length := curve.get_baked_length()

    if length < 0.1:
        return

    var count := maxi(
        1, ceili(length / SAMPLE_DISTANCE)
    )

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var triangles := 0

    for i in range(count):
        var d0 := length * float(i) / float(count)
        var d1 := length * float(i + 1) / float(count)

        var center_a := curve.sample_baked(d0)
        var center_b := curve.sample_baked(d1)

        if is_protected(center_a) or is_protected(center_b):
            continue

        var a: Vector3 = sampler.edge_point(
            curve, d0, -width * 0.5, height
        )

        var b: Vector3 = sampler.edge_point(
            curve, d0, width * 0.5, height
        )

        var c: Vector3 = sampler.edge_point(
            curve, d1, width * 0.5, height
        )

        var d: Vector3 = sampler.edge_point(
            curve, d1, -width * 0.5, height
        )

        if (
            is_protected(a)
            or is_protected(b)
            or is_protected(c)
            or is_protected(d)
        ):
            continue

        for vertex in [a, b, c, a, c, d]:
            surface.add_vertex(vertex)

        triangles += 2

    if triangles == 0:
        print("[UrbanPreview] Protected route: ", surface_name)
        return

    surface.generate_normals()

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = surface.commit()
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    print(
        "[UrbanPreview] ",
        surface_name,
        " | Triangles: ",
        triangles
    )
