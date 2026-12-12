extends RefCounted

const SEGMENTS := 32

const SOIL = preload(
    "res://assets/textures/environment/park_soil/farm_soil_diff_1k.jpg"
)

const LEAVES = preload(
    "res://assets/textures/environment/park_ground/brown_mud_leaves_01_diff_1k.jpg"
)

const ROCKS = preload(
    "res://assets/textures/environment/park_rocks/Ground086_1K-JPG_Color.jpg"
)

var rng := RandomNumberGenerator.new()


func generate(
    city: Node3D,
    positions: Array[Vector3]
) -> void:
    rng.seed = 918273

    var textures: Array[Texture2D] = [
        SOIL, LEAVES, ROCKS
    ]

    var surfaces: Array[SurfaceTool] = []
    var counts: Array[int] = [0, 0, 0]

    for texture in textures:
        var material := StandardMaterial3D.new()
        material.albedo_texture = texture
        material.vertex_color_use_as_albedo = true
        material.roughness = 1.0
        material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        surface.set_material(material)
        surfaces.append(surface)

    for origin in positions:
        var selection := rng.randf()
        var material_index := 0

        if selection > 0.45:
            material_index = 1

        if selection > 0.80:
            material_index = 2

        add_bed(
            surfaces[material_index],
            origin,
            material_index
        )

        counts[material_index] += 1

    var root := Node3D.new()
    root.name = "OrganicPlazaTreeBeds"
    city.add_child(root)

    for i in range(surfaces.size()):
        if counts[i] == 0:
            continue

        surfaces[i].generate_normals()

        var visual := MeshInstance3D.new()
        visual.name = "TreeBedSurface_%d" % i
        visual.mesh = surfaces[i].commit()
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        root.add_child(visual)

    print(
        "[PlazaTreeBeds] Soil: ", counts[0],
        " | Leaves: ", counts[1],
        " | Rocks: ", counts[2]
    )


func add_bed(
    surface: SurfaceTool,
    origin: Vector3,
    material_index: int
) -> void:
    var radius := rng.randf_range(2.0, 2.6)
    var aspect := rng.randf_range(0.75, 1.25)
    var rotation := rng.randf_range(0.0, TAU)
    var phase := rng.randf_range(0.0, TAU)

    var inner := PackedVector3Array()
    var outer := PackedVector3Array()
    var colors := PackedColorArray()

    var center := origin + Vector3.UP * 0.206

    for i in range(SEGMENTS):
        var angle := TAU * float(i) / float(SEGMENTS)

        var variation := (
            1.0
            + sin(angle * 3.0 + phase) * 0.14
            + sin(angle * 5.0 - phase) * 0.08
            + sin(angle * 7.0 + rotation) * 0.04
        )

        var offset := Vector2(
            cos(angle) * radius * variation,
            sin(angle) * radius * variation * aspect
        ).rotated(rotation)

        outer.append(
            center + Vector3(offset.x, 0.0, offset.y)
        )

        inner.append(
            center + Vector3(
                offset.x * 0.48,
                0.0,
                offset.y * 0.48
            )
        )

        var tint := Color.WHITE.darkened(
            rng.randf_range(0.02, 0.18)
        )

        if material_index != 2:
            var vegetation := clampf(
                0.45 + sin(angle * 3.0 + phase) * 0.35,
                0.0,
                0.85
            )

            tint = tint.lerp(
                Color("#70834b"),
                vegetation
            )

        colors.append(tint)

    var soil_color := Color("#c7b9a5")

    for i in range(SEGMENTS):
        var next := (i + 1) % SEGMENTS

        add_vertex(surface, center, soil_color)
        add_vertex(surface, inner[i], soil_color)
        add_vertex(surface, inner[next], soil_color)

        add_vertex(surface, inner[i], soil_color)
        add_vertex(surface, outer[i], colors[i])
        add_vertex(surface, outer[next], colors[next])

        add_vertex(surface, inner[i], soil_color)
        add_vertex(surface, outer[next], colors[next])
        add_vertex(surface, inner[next], soil_color)


func add_vertex(
    surface: SurfaceTool,
    point: Vector3,
    tint: Color
) -> void:
    surface.set_color(tint)
    surface.set_uv(
        Vector2(point.x, point.z) / 1.5
    )
    surface.add_vertex(point)
