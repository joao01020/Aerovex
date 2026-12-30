extends RefCounted

const FABRIC = preload(
    "res://assets/textures/environment/bed_fabric/Fabric045_1K-JPG_Color.jpg"
)

const FABRIC_NORMAL = preload(
    "res://assets/textures/environment/bed_fabric/Fabric045_1K-JPG_NormalGL.jpg"
)

const WOOD = preload(
    "res://assets/materials/environment/furniture_wood.tres"
)

var residence: Node3D


func generate(
    owner: Node3D,
    origin: Vector3,
    mattress: MeshInstance3D
) -> void:
    residence = owner

    var mattress_material := fabric_material(
        Color("#d5d2c9"), 5.0
    )

    var pillow_material := fabric_material(
        Color("#e4e1da"), 3.0
    )

    var blanket_material := fabric_material(
        Color("#344c64"), 5.0
    )

    # Preserve the existing interactive collision body.
    mattress.mesh = rounded_mesh(
        Vector3(1.4, 0.2, 2.2), 0.065
    )
    mattress.material_override = mattress_material

    create_frame(origin)

    create_visual(
        "SoftPillow",
        origin + Vector3(-0.04, 0.665, -0.75),
        rounded_mesh(
            Vector3(0.85, 0.17, 0.43), 0.08
        ),
        pillow_material
    )

    create_blanket(origin, blanket_material)

    print("[BedDetails] Detailed bed generated")


func fabric_material(
    tint: Color,
    repeat: float
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()

    material.albedo_texture = FABRIC
    material.albedo_color = tint
    material.roughness = 0.95

    material.normal_enabled = true
    material.normal_texture = FABRIC_NORMAL
    material.normal_scale = 0.25

    material.uv1_scale = Vector3(
        repeat, repeat, repeat
    )

    material.texture_filter = (
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    )

    return material


func create_frame(origin: Vector3) -> void:
    for x in [-0.64, 0.64]:
        for z in [-1.04, 1.04]:
            wooden_part(
                "BedLeg",
                origin + Vector3(float(x), 0.11, float(z)),
                Vector3(0.10, 0.22, 0.10)
            )

    wooden_part(
        "Headboard",
        origin + Vector3(0, 0.65, -1.13),
        Vector3(1.5, 0.85, 0.09)
    )

    wooden_part(
        "HeadboardTop",
        origin + Vector3(0, 1.09, -1.13),
        Vector3(1.54, 0.055, 0.12)
    )

    for x in [-0.70, 0.70]:
        wooden_part(
            "BedSideRail",
            origin + Vector3(float(x), 0.30, 0),
            Vector3(0.10, 0.23, 2.3)
        )

    wooden_part(
        "BedFootboard",
        origin + Vector3(0, 0.30, 1.10),
        Vector3(1.4, 0.23, 0.10)
    )


func wooden_part(
    object_name: String,
    location: Vector3,
    dimensions: Vector3
) -> void:
    create_visual(
        object_name,
        location,
        rounded_mesh(dimensions, 0.012),
        WOOD
    )


func create_visual(
    object_name: String,
    location: Vector3,
    mesh: Mesh,
    material: Material
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    visual.name = object_name
    visual.mesh = mesh
    visual.position = location
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    residence.add_child(visual, true)

    return visual


func rounded_mesh(
    dimensions: Vector3,
    radius: float
) -> ArrayMesh:
    var source := BoxMesh.new()
    source.size = dimensions
    source.subdivide_width = 12
    source.subdivide_height = 8
    source.subdivide_depth = 16

    var arrays := source.surface_get_arrays(0)

    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]

    var inner := dimensions * 0.5 - Vector3.ONE * radius

    for i in range(vertices.size()):
        var point := vertices[i]

        var core := Vector3(
            clampf(point.x, -inner.x, inner.x),
            clampf(point.y, -inner.y, inner.y),
            clampf(point.z, -inner.z, inner.z)
        )

        var direction := (point - core).normalized()

        vertices[i] = core + direction * radius
        normals[i] = direction

    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals

    var result := ArrayMesh.new()
    result.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES, arrays
    )

    return result


func create_blanket(
    origin: Vector3,
    material: StandardMaterial3D
) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var columns := 40
    var rows := 36

    for row in range(rows + 1):
        for column in range(columns + 1):
            var u := float(column) / float(columns)
            var v := float(row) / float(rows)

            var x := lerpf(-0.82, 0.82, u)
            var z := lerpf(-0.43, 1.17, v)

            var folds := (
                sin(x * 19.0 + z * 3.0) * 0.014
                + sin(z * 11.0 + x * 5.0) * 0.012
                + sin(x * 7.0 - z * 8.0) * 0.009
            )

            var side_drop := smoothstep(
                0.71, 0.82, absf(x)
            ) * 0.19

            var end_drop := smoothstep(
                1.11, 1.17, z
            ) * 0.17

            var y := (
                0.68 + folds
                - maxf(side_drop, end_drop)
            )

            surface.set_uv(Vector2(u, v))
            surface.add_vertex(Vector3(x, y, z))

    for row in range(rows):
        for column in range(columns):
            var a := row * (columns + 1) + column
            var b := a + 1
            var c := a + columns + 1
            var d := c + 1

            surface.add_index(a)
            surface.add_index(b)
            surface.add_index(c)

            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(c)

    surface.generate_normals()
    surface.generate_tangents()

    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    create_visual(
        "DrapedBlanket",
        origin,
        surface.commit(),
        material
    )
