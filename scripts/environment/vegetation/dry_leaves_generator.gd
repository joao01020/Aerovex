extends Node3D

# ========================================
# CONFIGURATION
# ========================================

const LEAVES_PER_TREE := 18
const MIN_RADIUS := 0.40
const MAX_RADIUS := 1.75
const VIEW_DISTANCE := 18.0

const PALETTE := [
    Color("#805126"),
    Color("#a47437"),
    Color("#644026"),
    Color("#9d773d"),
    Color("#82703c")
]

var pending: Array[Vector3] = []

var leaf_mesh: ArrayMesh
var leaf_material: StandardMaterial3D

var total_leaves := 0
var total_batches := 0


# ========================================
# INITIALIZATION
# ========================================

func _ready() -> void:
    leaf_mesh = build_leaf_mesh()

    leaf_material = StandardMaterial3D.new()

    leaf_material.vertex_color_use_as_albedo = true
    leaf_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    leaf_material.roughness = 1.0
    leaf_material.metallic = 0.0

    set_physics_process(false)


func register_tree(origin: Vector3) -> void:
    pending.append(origin)

    set_physics_process(true)


# ========================================
# INCREMENTAL GENERATION
# ========================================

func _physics_process(_delta: float) -> void:

    if pending.is_empty():
        set_physics_process(false)
        return

    var origin: Vector3 = pending.pop_front()

    create_leaf_batch(origin)

    if pending.is_empty():

        print(
            "[DryLeaves] Leaves: ",
            total_leaves,
            " | Batches: ",
            total_batches
        )

        set_physics_process(false)


# ========================================
# LEAF DISTRIBUTION
# ========================================

func create_leaf_batch(origin: Vector3) -> void:

    var rng := RandomNumberGenerator.new()

    rng.seed = hash(
        Vector3i(
            roundi(origin.x * 100.0),
            roundi(origin.y * 100.0),
            roundi(origin.z * 100.0)
        )
    )

    var anchor := to_local(origin)

    var transforms: Array[Transform3D] = []
    var colors: Array[Color] = []

    for i in range(LEAVES_PER_TREE):

        var direction := rng.randf_range(0.0, TAU)

        var radius := sqrt(
            lerpf(
                MIN_RADIUS * MIN_RADIUS,
                MAX_RADIUS * MAX_RADIUS,
                rng.randf()
            )
        )

        var sample := origin + Vector3(
            cos(direction) * radius,
            0.0,
            sin(direction) * radius
        )

        var query := PhysicsRayQueryParameters3D.create(
            sample + Vector3.UP * 1.0,
            sample - Vector3.UP * 0.8
        )

        query.collide_with_areas = false

        var hit := get_world_3d().direct_space_state.intersect_ray(
            query
        )

        if hit.is_empty():
            continue

        var point: Vector3 = hit["position"]
        var normal: Vector3 = hit["normal"]

        # Avoid walls and steep surfaces.
        if normal.dot(Vector3.UP) < 0.85:
            continue

        # Avoid furniture and elevated surfaces.
        if absf(point.y - origin.y) > 0.22:
            continue

        var normal_local := (
            global_transform.basis.inverse() * normal
        ).normalized()

        var rotation := Basis(
            Quaternion(Vector3.UP, normal_local)
        ) * Basis(
            Vector3.UP,
            rng.randf_range(0.0, TAU)
        )

        var size := rng.randf_range(0.60, 1.40)

        var scale_value := Vector3(
            size * rng.randf_range(0.80, 1.20),
            size,
            size
        )

        transforms.append(
            Transform3D(
                rotation.scaled_local(scale_value),
                to_local(point + normal * 0.009) - anchor
            )
        )

        colors.append(
            PALETTE[
                rng.randi_range(
                    0,
                    PALETTE.size() - 1
                )
            ]
        )

    if transforms.is_empty():
        return

    create_multimesh(
        anchor,
        transforms,
        colors
    )


# ========================================
# MULTIMESH RENDERING
# ========================================

func create_multimesh(
    anchor: Vector3,
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> void:

    var mm := MultiMesh.new()

    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = leaf_mesh

    mm.instance_count = transforms.size()

    for i in range(transforms.size()):

        mm.set_instance_transform(
            i, transforms[i]
        )

        mm.set_instance_color(
            i, colors[i]
        )

    var batch := MultiMeshInstance3D.new()

    batch.name = "DryLeafBatch_%03d" % total_batches

    batch.multimesh = mm
    batch.material_override = leaf_material

    batch.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    batch.visibility_range_end = VIEW_DISTANCE
    batch.visibility_range_end_margin = 2.0

    batch.position = anchor

    add_child(batch)

    total_leaves += transforms.size()
    total_batches += 1


# ========================================
# CURVED LEAF GEOMETRY
# ========================================

func build_leaf_mesh() -> ArrayMesh:

    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var outline := PackedVector3Array([
        Vector3(0.000, 0.007, -0.050),
        Vector3(0.016, 0.001, -0.030),
        Vector3(0.025, 0.000, -0.006),
        Vector3(0.018, 0.002, 0.023),
        Vector3(0.000, 0.006, 0.047),
        Vector3(-0.018, 0.001, 0.024),
        Vector3(-0.024, 0.000, -0.003),
        Vector3(-0.013, 0.002, -0.030)
    ])

    var ridge := Vector3(
        0.0, 0.009, 0.0
    )

    for i in range(outline.size()):

        st.set_color(
            Color(1.0, 1.0, 1.0)
        )

        st.add_vertex(ridge)

        st.set_color(
            Color(0.78, 0.73, 0.66)
        )

        st.add_vertex(outline[i])

        st.set_color(
            Color(0.78, 0.73, 0.66)
        )

        st.add_vertex(
            outline[(i + 1) % outline.size()]
        )

    st.generate_normals()

    return st.commit()
