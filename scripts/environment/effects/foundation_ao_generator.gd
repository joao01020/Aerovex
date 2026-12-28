extends RefCounted

var footprints: Array[Dictionary] = []

var transforms: Array[Transform3D] = []

var colors: Array[Color] = []


func register_volume(
    center: Vector3,
    size_value: Vector3,
    residential: bool,
    wall_enabled: bool = true
) -> void:

    var bottom := (
        center.y - size_value.y * 0.5
    )

    # Only register foundations touching the ground.

    if (
        bottom < -0.35
        or bottom > 0.45
        or size_value.x < 2.0
        or size_value.z < 2.0
        or size_value.y < 2.0
    ):
        return

    var size_xz := Vector2(
        size_value.x,
        size_value.z
    )

    var rect := Rect2(
        Vector2(center.x, center.z)
        - size_xz * 0.5,
        size_xz
    )

    # Avoid duplicate foundations.

    for e in footprints:

        var previous: Rect2 = e["rect"]

        if previous.is_equal_approx(rect):
            return

    footprints.append({
        "rect": rect,
        "bottom": bottom,
        "residential": residential,
        "wall_enabled": wall_enabled
    })


# ==============================================
# REMOVE INTERNAL AND OVERLAPPING EDGES
# ==============================================

func exposed_segments(
    index: int,
    along_x: bool,
    side: float
) -> Array[Vector2]:

    var rect: Rect2 = footprints[index]["rect"]

    var begin := (
        rect.position.x
        if along_x else rect.position.y
    )

    var finish := (
        rect.end.x
        if along_x else rect.end.y
    )

    var edge := (
        (rect.end.y if side > 0 else rect.position.y)
        if along_x else
        (rect.end.x if side > 0 else rect.position.x)
    )

    var test := edge + side * 0.015

    var segments: Array[Vector2] = [
        Vector2(begin, finish)
    ]

    for other_index in range(footprints.size()):

        if other_index == index:
            continue

        var other: Rect2 = (
            footprints[other_index]["rect"]
        )

        var lo := (
            other.position.y
            if along_x else other.position.x
        )

        var hi := (
            other.end.y
            if along_x else other.end.x
        )

        var other_edge := hi if side > 0 else lo

        var duplicate_edge := (
            absf(other_edge - edge) < 0.015
            and other_index < index
        )

        if not duplicate_edge:

            if test <= lo or test >= hi:
                continue

        var cut_lo := (
            other.position.x
            if along_x else other.position.y
        )

        var cut_hi := (
            other.end.x
            if along_x else other.end.y
        )

        var remaining: Array[Vector2] = []

        for segment in segments:

            if (
                cut_hi <= segment.x
                or cut_lo >= segment.y
            ):

                remaining.append(segment)
                continue

            if cut_lo > segment.x:

                remaining.append(
                    Vector2(
                        segment.x,
                        minf(segment.y, cut_lo)
                    )
                )

            if cut_hi < segment.y:

                remaining.append(
                    Vector2(
                        maxf(segment.x, cut_hi),
                        segment.y
                    )
                )

        segments = remaining

    return segments


# ==============================================
# REGISTER LOW POLYGON AO STRIPS
# ==============================================

func add_strip(
    origin: Vector3,
    tangent: Vector3,
    extension: Vector3,
    length: float,
    depth: float,
    opacity: float
) -> void:

    var basis := Basis(
        tangent * length,
        extension * depth,
        tangent.cross(extension)
    )

    transforms.append(
        Transform3D(basis, origin)
    )

    colors.append(
        Color(1.0, 1.0, 1.0, opacity)
    )


func prepare() -> void:

    for i in range(footprints.size()):

        var data := footprints[i]

        var rect: Rect2 = data["rect"]

        var residential: bool = (
            data["residential"]
        )

        var ground_y := (
            0.0 if residential else 0.20
        )

        for along_x in [true, false]:

            for side in [-1.0, 1.0]:

                var edge := (
                    (
                        rect.end.y
                        if side > 0
                        else rect.position.y
                    )
                    if along_x else
                    (
                        rect.end.x
                        if side > 0
                        else rect.position.x
                    )
                )

                var tangent := (
                    Vector3.RIGHT
                    if along_x
                    else Vector3.BACK
                )

                var outward := (
                    Vector3(0, 0, side)
                    if along_x
                    else Vector3(side, 0, 0)
                )

                for segment in exposed_segments(
                    i, along_x, side
                ):

                    var length := (
                        segment.y - segment.x
                    )

                    if length < 0.05:
                        continue

                    var middle := (
                        segment.x + segment.y
                    ) * 0.5

                    var origin := (
                        Vector3(
                            middle,
                            ground_y + 0.014,
                            edge
                        )
                        if along_x else
                        Vector3(
                            edge,
                            ground_y + 0.014,
                            middle
                        )
                    )

                    # Ground contact AO.

                    add_strip(
                        origin,
                        tangent,
                        outward,
                        length,
                        0.48 if residential else 0.82,
                        0.22 if residential else 0.28
                    )

                    if not data["wall_enabled"]:
                        continue

                    # Lower facade AO.

                    origin.y = (
                        float(data["bottom"]) + 0.012
                    )

                    origin += outward * 0.008

                    add_strip(
                        origin,
                        tangent,
                        Vector3.UP,
                        length,
                        0.42 if residential else 0.62,
                        0.13 if residential else 0.17
                    )


# ==============================================
# CREATE SHARED MESH
# ==============================================

func create_mesh() -> ArrayMesh:

    var arrays := []

    arrays.resize(Mesh.ARRAY_MAX)

    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
        Vector3(-0.5, 0, 0),
        Vector3( 0.5, 0, 0),
        Vector3( 0.5, 1, 0),
        Vector3(-0.5, 1, 0)
    ])

    arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
        Vector2(0, 0),
        Vector2(1, 0),
        Vector2(1, 1),
        Vector2(0, 1)
    ])

    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([
        0, 1, 2,
        0, 2, 3
    ])

    var mesh := ArrayMesh.new()

    mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    var material := ShaderMaterial.new()

    material.shader = preload(
        "res://shaders/environment/foundation_ao.gdshader"
    )

    mesh.surface_set_material(
        0, material
    )

    return mesh


# ==============================================
# CREATE STATIC MULTIMESH
# ==============================================

func generate(city: Node3D) -> void:

    if city.has_node("FoundationAOBatch"):
        return

    # Player residence has a usable interior.
    # Only add exterior ground contact AO.

    var residence := city.get_node_or_null(
        "../PlayerResidence"
    ) as Node3D

    if residence != null:

        register_volume(
            city.to_local(
                residence.global_position
            ) + Vector3(0, 1.6, 0),
            Vector3(10, 3, 8),
            true,
            false
        )

    prepare()

    if transforms.is_empty():
        return

    var batch := MultiMesh.new()

    batch.transform_format = (
        MultiMesh.TRANSFORM_3D
    )

    batch.use_colors = true

    batch.mesh = create_mesh()

    batch.instance_count = transforms.size()

    for i in range(transforms.size()):

        batch.set_instance_transform(
            i, transforms[i]
        )

        batch.set_instance_color(
            i, colors[i]
        )

    var visual := MultiMeshInstance3D.new()

    visual.name = "FoundationAOBatch"

    visual.multimesh = batch

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    city.add_child(visual)

    print(
        "[FoundationAO] Foundations: ",
        footprints.size()
    )

    print(
        "[FoundationAO] Static strips: ",
        transforms.size()
    )

    print(
        "[FoundationAO] Triangles: ",
        transforms.size() * 2
    )
