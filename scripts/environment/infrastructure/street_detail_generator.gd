extends RefCounted

# ========================================
# CONFIGURATION
# ========================================

const MAX_DRAINS := 12
const CURB_OFFSET := 0.29

var rng := RandomNumberGenerator.new()

var drains: Array[Transform3D] = []

var papers: Array[Transform3D] = []
var paper_colors: Array[Color] = []

var cans: Array[Transform3D] = []
var can_colors: Array[Color] = []

var bottles: Array[Transform3D] = []
var bottle_colors: Array[Color] = []

var gutter_leaves: Array[Transform3D] = []
var gutter_leaf_colors: Array[Color] = []

var dirt_patches: Array[Transform3D] = []

var material: StandardMaterial3D


# ========================================
# CITY INTEGRATION
# ========================================

func generate(city: Node3D, pavements: Array) -> void:

    if city.has_node("StreetDrainDetails"):
        return

    rng.seed = 20261226

    material = StandardMaterial3D.new()

    material.vertex_color_use_as_albedo = true
    material.roughness = 0.95

    material.cull_mode = (
        BaseMaterial3D.CULL_DISABLED
    )

    var block_count := int(city.get("blocks"))
    var block_size := float(city.get("block_size"))
    var road_width := float(city.get("road_width"))

    var spacing := block_size + road_width
    var center := float(block_count - 1) * 0.5
    var half_road := road_width * 0.5

    var axes: Array[float] = []

    for i in range(block_count - 1):
        axes.append(
            (float(i) - center + 0.5) * spacing
        )

    var candidates: Array[Dictionary] = []

    for value in pavements:

        var t: Transform3D = value

        var options: Array[Dictionary] = []

        for direction in [
            Vector3.RIGHT,
            Vector3.LEFT,
            Vector3.FORWARD,
            Vector3.BACK
        ]:

            var normal: Vector3 = (
                t.basis * direction
            ).normalized()

            if maxf(absf(normal.x), absf(normal.z)) < 0.98:
                continue

            var edge: Vector3 = t * (direction * 0.5)

            var tangent := Vector3(
                normal.z,
                0.0,
                -normal.x
            )

            var edge_axis := (
                edge.x if absf(normal.x) > 0.9
                else edge.z
            )

            var road_axis := edge_axis + half_road * (
                normal.x if absf(normal.x) > 0.9
                else normal.z
            )

            var is_road := false

            for axis in axes:

                if absf(road_axis - axis) < 0.45:
                    is_road = true
                    break

            if not is_road:
                continue

            var half_length := (
                t.basis.z.length()
                if absf(direction.x) > 0.9
                else t.basis.x.length()
            ) * 0.5

            if half_length < 3.0:
                continue

            var side := -1.0 if rng.randf() < 0.5 else 1.0

            edge += tangent * side * (
                half_length - 2.8
            )

            # Avoid irregular residential roads.
            if edge.x > 22.0 and absf(edge.z) < 50.0:
                continue

            # Avoid pedestrian streets.
            if absf(normal.x) > 0.9:
                if city.has_method("is_pedestrian_street"):
                    if bool(city.call(
                        "is_pedestrian_street",
                        road_axis,
                        edge.z
                    )):
                        continue

            var road_y := maxf(
                0.0,
                t.origin.y - t.basis.y.length() * 0.5
            )

            var pavement_y := (
                t.origin.y + t.basis.y.length() * 0.5
            )

            options.append({
                "edge": edge,
                "normal": normal,
                "tangent": tangent,
                "road_y": road_y,
                "pavement_y": pavement_y
            })

        if not options.is_empty():

            candidates.append(
                options[rng.randi_range(
                    0, options.size() - 1
                )]
            )

    while not candidates.is_empty() and drains.size() < MAX_DRAINS:

        var index := rng.randi_range(
            0, candidates.size() - 1
        )

        var item: Dictionary = candidates[index]

        candidates.remove_at(index)

        place_detail(item)

    var root := Node3D.new()

    root.name = "StreetDrainDetails"

    city.add_child(root)

    create_batch(
        root, "DrainGrates",
        build_drain(), drains, []
    )

    create_batch(
        root, "GutterLeaves",
        build_gutter_leaf(),
        gutter_leaves,
        gutter_leaf_colors
    )

    create_batch(
        root, "GutterDirt",
        build_dirt(),
        dirt_patches,
        []
    )

    var job := AmbientLitterJob.new()

    root.add_child(job)

    job.configure(self, city, root)


# ========================================
# OBJECT PLACEMENT
# ========================================

func place_detail(item: Dictionary) -> void:

    var edge: Vector3 = item["edge"]
    var normal: Vector3 = item["normal"]
    var tangent: Vector3 = item["tangent"]

    var road_y: float = item["road_y"]

    var origin := edge + normal * CURB_OFFSET

    origin.y = road_y + 0.014

    var heading := atan2(normal.x, normal.z)

    drains.append(
        Transform3D(
            Basis(Vector3.UP, heading),
            origin
        )
    )

    var profile := (drains.size() - 1) % 5

    match profile:

        0:
            # Clean drain.
            pass

        1:
            # Leaves and one bottle.
            add_gutter_leaves(
                origin, tangent, normal, 5
            )

            place_litter_at(
                gutter_point(origin, tangent, normal, 1.0),
                "bottle"
            )

        2:
            # Two bottles and a few leaves.
            add_gutter_leaves(
                origin, tangent, normal, 3
            )

            place_litter_at(
                gutter_point(origin, tangent, normal, 1.0),
                "bottle"
            )

            place_litter_at(
                gutter_point(origin, tangent, normal, -1.0),
                "bottle"
            )

        3:
            # Paper, can and accumulated dirt.
            for i in range(2):

                place_litter_at(
                    gutter_point(origin, tangent, normal, 1.0),
                    "paper"
                )

            place_litter_at(
                gutter_point(origin, tangent, normal, -1.0),
                "can"
            )

            dirt_patches.append(
                Transform3D(
                    Basis(Vector3.UP, heading),
                    origin + tangent * 0.52 + Vector3.UP * 0.002
                )
            )

        4:
            # Mostly dry leaves.
            add_gutter_leaves(
                origin, tangent, normal, 7
            )

            place_litter_at(
                gutter_point(origin, tangent, normal, -1.0),
                "paper"
            )


func gutter_point(
    origin: Vector3,
    tangent: Vector3,
    normal: Vector3,
    side: float
) -> Vector3:

    return (
        origin
        + tangent * side * rng.randf_range(0.48, 0.95)
        + normal * rng.randf_range(-0.05, 0.16)
        + Vector3.UP * 0.006
    )


func place_litter_at(
    point: Vector3,
    kind: String
) -> void:

    var basis := Basis(
        Vector3.UP,
        rng.randf_range(0.0, TAU)
    )

    var size := rng.randf_range(0.75, 1.12)

    match kind:

        "paper":

            papers.append(
                Transform3D(
                    basis.scaled_local(Vector3.ONE * size),
                    point
                )
            )

            paper_colors.append([
                Color("#bbb5a4"),
                Color("#dad6c9"),
                Color("#a99c88")
            ][rng.randi_range(0, 2)])

        "can":

            point.y += 0.032 * size

            basis = basis * Basis(
                Vector3.RIGHT,
                PI * 0.5
            )

            cans.append(
                Transform3D(
                    basis.scaled_local(Vector3.ONE * size),
                    point
                )
            )

            can_colors.append([
                Color("#8e9c98"),
                Color("#80634b"),
                Color("#57716b")
            ][rng.randi_range(0, 2)])

        "bottle":

            bottles.append(
                Transform3D(
                    basis.scaled_local(Vector3.ONE * size),
                    point
                )
            )

            bottle_colors.append([
                Color("#736044"),
                Color("#576b45"),
                Color("#92938a")
            ][rng.randi_range(0, 2)])


func add_gutter_leaves(
    origin: Vector3,
    tangent: Vector3,
    normal: Vector3,
    count: int
) -> void:

    for i in range(count):

        var point := (
            origin
            + tangent * rng.randf_range(-0.55, 0.55)
            + normal * rng.randf_range(-0.14, 0.18)
            + Vector3.UP * 0.012
        )

        var size := rng.randf_range(0.65, 1.25)

        var basis := Basis(
            Vector3.UP,
            rng.randf_range(0.0, TAU)
        )

        gutter_leaves.append(
            Transform3D(
                basis.scaled_local(Vector3.ONE * size),
                point
            )
        )

        gutter_leaf_colors.append([
            Color("#805126"),
            Color("#a47437"),
            Color("#644026")
        ][rng.randi_range(0, 2)])


func build_gutter_leaf() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var outline := PackedVector3Array([
        Vector3(0.0, 0.005, -0.043),
        Vector3(0.019, 0.0, -0.014),
        Vector3(0.018, 0.001, 0.015),
        Vector3(0.0, 0.006, 0.043),
        Vector3(-0.018, 0.001, 0.015),
        Vector3(-0.019, 0.0, -0.014)
    ])

    for i in range(outline.size()):

        st.set_color(Color.WHITE)
        st.add_vertex(Vector3(0, 0.007, 0))

        st.set_color(Color(0.78, 0.73, 0.66))
        st.add_vertex(outline[i])

        st.set_color(Color(0.78, 0.73, 0.66))
        st.add_vertex(
            outline[(i + 1) % outline.size()]
        )

    st.generate_normals()

    return st.commit()


func build_dirt() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var outline := PackedVector3Array([
        Vector3(-0.18, 0.0, -0.065),
        Vector3(-0.05, 0.0, -0.10),
        Vector3(0.16, 0.0, -0.05),
        Vector3(0.19, 0.0, 0.03),
        Vector3(0.06, 0.0, 0.10),
        Vector3(-0.16, 0.0, 0.05)
    ])

    for i in range(outline.size()):

        st.set_normal(Vector3.UP)

        st.set_color(Color("#4e4536"))
        st.add_vertex(Vector3.ZERO)

        st.set_color(Color("#5c5343"))
        st.add_vertex(outline[i])

        st.set_color(Color("#5c5343"))
        st.add_vertex(
            outline[(i + 1) % outline.size()]
        )

    return st.commit()


func finish_litter(root: Node3D) -> void:

    create_batch(
        root, "PaperScraps",
        build_paper(),
        papers,
        paper_colors
    )

    var can_mesh := CylinderMesh.new()

    can_mesh.top_radius = 0.031
    can_mesh.bottom_radius = 0.031
    can_mesh.height = 0.115
    can_mesh.radial_segments = 8
    can_mesh.rings = 1

    create_batch(
        root, "DiscardedCans",
        can_mesh,
        cans,
        can_colors
    )

    create_batch(
        root, "DiscardedBottles",
        build_bottle(),
        bottles,
        bottle_colors
    )

    print(
        "[StreetDetails] Drains: ",
        drains.size(),
        " | Litter: ",
        papers.size() + cans.size() + bottles.size(),
        " | Gutter leaves: ",
        gutter_leaves.size()
    )


# ========================================
# MULTIMESH BATCHING
# ========================================

func create_batch(
    root: Node3D,
    name_value: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array
) -> void:

    if transforms.is_empty():
        return

    var mm := MultiMesh.new()

    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = not colors.is_empty()
    mm.mesh = mesh

    mm.instance_count = transforms.size()

    for i in range(transforms.size()):

        mm.set_instance_transform(
            i, transforms[i]
        )

        if mm.use_colors:
            mm.set_instance_color(i, colors[i])

    var visual := MultiMeshInstance3D.new()

    visual.name = name_value
    visual.multimesh = mm
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)


# ========================================
# RECTANGULAR SURFACE
# ========================================

func rect(
    st: SurfaceTool,
    x0: float,
    x1: float,
    z0: float,
    z1: float,
    y: float,
    color: Color
) -> void:

    for p in [
        Vector3(x0, y, z0),
        Vector3(x1, y, z0),
        Vector3(x0, y, z1),

        Vector3(x1, y, z0),
        Vector3(x1, y, z1),
        Vector3(x0, y, z1)
    ]:

        st.set_normal(Vector3.UP)
        st.set_color(color)
        st.add_vertex(p)


# ========================================
# STORM DRAIN MODEL
# ========================================

func build_drain() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    # Dark recessed area.
    rect(
        st, -0.37, 0.37, -0.19, 0.19,
        0.002, Color("#151614")
    )

    var frame := Color("#81847a")

    # Metal frame.
    rect(st, -0.37, 0.37, -0.19, -0.15, 0.006, frame)
    rect(st, -0.37, 0.37, 0.15, 0.19, 0.006, frame)
    rect(st, -0.37, -0.33, -0.15, 0.15, 0.006, frame)
    rect(st, 0.33, 0.37, -0.15, 0.15, 0.006, frame)

    # Drain bars.
    for i in range(10):

        var x := -0.303 + float(i) * 0.065

        var color := (
            Color("#81847a")
            if i % 3 != 0
            else Color("#6d6f64")
        )

        rect(
            st,
            x,
            x + 0.025,
            -0.15,
            0.15,
            0.006,
            color
        )

    return st.commit()


# ========================================
# CRUMPLED PAPER MODEL
# ========================================

func build_paper() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var outline := PackedVector3Array([
        Vector3(-0.06, 0.004, -0.04),
        Vector3(0.03, 0.007, -0.052),
        Vector3(0.065, 0.003, -0.012),
        Vector3(0.045, 0.008, 0.05),
        Vector3(-0.035, 0.003, 0.035),
        Vector3(-0.066, 0.007, 0.009)
    ])

    for i in range(outline.size()):

        st.set_color(Color.WHITE)

        st.add_vertex(
            Vector3(0.006, 0.019, -0.004)
        )

        st.set_color(
            Color(0.73, 0.73, 0.73)
        )

        st.add_vertex(outline[i])

        st.set_color(
            Color(0.86, 0.86, 0.86)
        )

        st.add_vertex(
            outline[(i + 1) % outline.size()]
        )

    st.generate_normals()

    return st.commit()


# ========================================
# DISCARDED BOTTLE MODEL
# ========================================

func build_bottle() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var lengths := [
        -0.105, -0.085, 0.035, 0.065, 0.101
    ]

    var radii := [
        0.023, 0.030, 0.030, 0.014, 0.013
    ]

    for i in range(lengths.size() - 1):
        for j in range(8):

            var a := float(j) * TAU / 8.0

            var b := float(j + 1) * TAU / 8.0

            var p0 := Vector3(
                cos(a) * radii[i],
                0.031 + sin(a) * radii[i],
                lengths[i]
            )

            var p1 := Vector3(
                cos(b) * radii[i],
                0.031 + sin(b) * radii[i],
                lengths[i]
            )

            var p2 := Vector3(
                cos(a) * radii[i + 1],
                0.031 + sin(a) * radii[i + 1],
                lengths[i + 1]
            )

            var p3 := Vector3(
                cos(b) * radii[i + 1],
                0.031 + sin(b) * radii[i + 1],
                lengths[i + 1]
            )

            for point in [
                p0, p1, p2,
                p1, p3, p2
            ]:

                st.set_color(Color.WHITE)
                st.add_vertex(point)

    st.generate_normals()

    return st.commit()


class AmbientLitterJob:
    extends Node3D

    var generator
    var city: Node3D
    var batch_root: Node3D

    var samples: Array[Dictionary] = []


    func configure(
        source,
        city_node: Node3D,
        target: Node3D
    ) -> void:

        generator = source
        city = city_node
        batch_root = target

        var bench_index := 0

        for value in city.get_meta(
            "street_bench_placements",
            []
        ):

            var p: Vector4 = value

            # Only selected benches.
            if bench_index % 2 == 0:

                var side := (
                    1.0 if bench_index % 4 == 0
                    else -1.0
                )

                var base := Vector3(
                    p.x, p.y, p.z
                )

                var offset := Basis(
                    Vector3.UP, p.w
                ) * Vector3(
                    side * 1.25,
                    0.0,
                    0.15
                )

                samples.append({
                    "point": city.to_global(base + offset),
                    "kind": "paper" if bench_index % 4 == 0 else "can"
                })

            bench_index += 1

        var tree_index := 0

        for item in city.get_tree().get_nodes_in_group(
            "street_litter_tree"
        ):

            var tree := item as Node3D

            if tree == null:
                continue

            # One in every three trees.
            if tree_index % 3 == 0:

                var angle := float(tree_index) * 2.399963

                var offset := Vector3(
                    cos(angle),
                    0.0,
                    sin(angle)
                ) * 1.1

                samples.append({
                    "point": tree.global_position + offset,
                    "kind": "bottle" if tree_index % 2 == 0 else "paper"
                })

            tree_index += 1


    func _physics_process(_delta: float) -> void:

        if generator == null:
            return

        for i in range(mini(samples.size(), 6)):

            var sample: Dictionary = samples.pop_front()

            var origin: Vector3 = sample["point"]

            var query := PhysicsRayQueryParameters3D.create(
                origin + Vector3.UP * 0.65,
                origin - Vector3.UP * 0.6
            )

            query.collide_with_areas = false

            var hit := get_world_3d().direct_space_state.intersect_ray(
                query
            )

            if hit.is_empty():
                continue

            var point: Vector3 = hit["position"]
            var normal: Vector3 = hit["normal"]

            if normal.dot(Vector3.UP) < 0.85:
                continue

            if absf(point.y - origin.y) > 0.15:
                continue

            point.y += 0.012

            generator.place_litter_at(
                city.to_local(point),
                String(sample["kind"])
            )

        if samples.is_empty():

            generator.finish_litter(batch_root)

            generator = null

            set_physics_process(false)

            queue_free()
