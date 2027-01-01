extends Node3D

# ========================================
# CONFIGURATION
# ========================================

const CHUNK_SIZE := 8.0
const RADIUS := 18.0
const DENSITY := 6
const SAMPLES_PER_FRAME := 48
const CITY_LIMIT := 90.0

const EDGE_MARGIN := 0.20

var city_node: Node3D
var residential_lawn_preview := false

var city_extent := 0.0
var road_half_width := 0.0

var road_centers: Array[float] = []
var pavement_exclusions: Array[Rect2] = []

var exclusions_ready := false

var allowed_regions: Array[PackedVector2Array] = [

    # Region 01
    PackedVector2Array([
        Vector2(22.265, -13.929),
        Vector2(59.676, 28.907),
        Vector2(45.334, -22.653)
    ]),

    # Region 02
    PackedVector2Array([
        Vector2(23.201, -3.540),
        Vector2(23.523, -3.540),
        Vector2(23.523, 2.018),
        Vector2(23.201, 2.018)
    ]),

    # Region 03 - expanded residential lawn
    PackedVector2Array([
        Vector2(22.450, -7.991),
        Vector2(27.750, -7.991),
        Vector2(27.750, 10.098),
        Vector2(22.450, 10.098)
    ])
]

const EXCLUSION_TRANSITION := 4.0

var grass_exclusion_region := PackedVector2Array([
    Vector2(29.637, -12.332),
    Vector2(47.898, -11.682),
    Vector2(48.512, -9.936),
    Vector2(49.577, -6.722),
    Vector2(46.251, 3.138)
])

var terrain_mesh: MeshInstance3D
var tuft_mesh: ArrayMesh
var grass_material: ShaderMaterial

var chunks: Dictionary = {}
var pending: Array[Vector2i] = []

var rng := RandomNumberGenerator.new()
var update_timer := 0.0

var job_active := false
var job_key := Vector2i.ZERO
var samples_left := 0

var transforms: Array[Transform3D] = []
var colors: Array[Color] = []


# ========================================
# INITIALIZATION
# ========================================

func _ready() -> void:
    residential_lawn_preview = (
        "--preview-residential-ground"
        in OS.get_cmdline_user_args()
    )

    terrain_mesh = get_parent().get_node_or_null(
        "TerrainMesh"
    ) as MeshInstance3D

    if terrain_mesh == null:
        push_warning("[Grass] Terrain mesh not found.")
        set_physics_process(false)
        return

    tuft_mesh = build_tuft()

    grass_material = ShaderMaterial.new()

    grass_material.shader = preload(
        "res://shaders/environment/grass.gdshader"
    )

    print("[Grass] Procedural vegetation initialized.")


# ========================================
# STREAMING
# ========================================

func _physics_process(delta: float) -> void:
    if not exclusions_ready:
        if not cache_exclusions():
            return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var p := to_local(camera.global_position)
    var center := Vector2(p.x, p.z)

    update_timer -= delta

    if update_timer <= 0.0:
        update_timer = 0.25
        refresh_chunks(center)

    if not job_active:
        if pending.is_empty():
            return

        start_chunk(pending.pop_front())

    for i in range(
        mini(SAMPLES_PER_FRAME, samples_left)
    ):
        sample_grass()
        samples_left -= 1

    if samples_left == 0:
        finish_chunk()


func chunk_center(key: Vector2i) -> Vector2:
    return (
        Vector2(key) + Vector2(0.5, 0.5)
    ) * CHUNK_SIZE


func refresh_chunks(center: Vector2) -> void:
    for key in chunks.keys():
        if chunk_center(key).distance_to(center) > RADIUS + 12.0:

            var node := chunks[key] as Node3D

            if is_instance_valid(node):
                node.queue_free()

            chunks.erase(key)

    if job_active:
        if chunk_center(job_key).distance_to(center) > RADIUS + 12.0:
            job_active = false

    pending.clear()

    var base := Vector2i(
        floori(center.x / CHUNK_SIZE),
        floori(center.y / CHUNK_SIZE)
    )

    var radius_cells := ceili(
        RADIUS / CHUNK_SIZE
    ) + 1

    for z in range(-radius_cells, radius_cells + 1):
        for x in range(-radius_cells, radius_cells + 1):

            var key := base + Vector2i(x, z)
            var c := chunk_center(key)

            if maxf(absf(c.x), absf(c.y)) > CITY_LIMIT + CHUNK_SIZE:
                continue

            if c.distance_to(center) > RADIUS:
                continue

            if chunks.has(key):
                continue

            if job_active and job_key == key:
                continue

            pending.append(key)

    pending.sort_custom(
        func(a: Vector2i, b: Vector2i) -> bool:
            return (
                chunk_center(a).distance_squared_to(center)
                < chunk_center(b).distance_squared_to(center)
            )
    )


func start_chunk(key: Vector2i) -> void:
    job_key = key
    job_active = true

    rng.seed = hash(
        Vector3i(key.x, key.y, 2026)
    )

    samples_left = int(
        CHUNK_SIZE * CHUNK_SIZE * DENSITY
    )

    transforms.clear()
    colors.clear()


# ========================================
# TERRAIN DETECTION
# ========================================

func cache_exclusions() -> bool:
    city_node = get_parent().get_parent().get_node_or_null(
        "City"
    ) as Node3D

    if city_node == null:
        return false

    if not city_node.is_node_ready():
        return false

    var block_count := int(city_node.get("blocks"))
    var block_size := float(city_node.get("block_size"))
    var road_width := float(city_node.get("road_width"))

    if block_count < 2 or block_size <= 0.0 or road_width <= 0.0:
        return false

    var spacing := block_size + road_width

    var center := float(
        block_count - 1
    ) / 2.0

    city_extent = (
        center * spacing + block_size * 0.5
    )

    road_half_width = road_width * 0.5

    for i in range(block_count - 1):

        road_centers.append(
            (float(i) - center + 0.5) * spacing
        )

    for value in city_node.get_meta(
        "grass_pavement_transforms",
        []
    ):
        var t: Transform3D = value

        var first := t * Vector3(
            -0.5,
            0.0,
            -0.5
        )

        var rect := Rect2(
            Vector2(first.x, first.z),
            Vector2.ZERO
        )

        for x in [-0.5, 0.5]:
            for z in [-0.5, 0.5]:

                var corner := t * Vector3(
                    x, 0.0, z
                )

                rect = rect.expand(
                    Vector2(corner.x, corner.z)
                )

        pavement_exclusions.append(
            rect.grow(EDGE_MARGIN)
        )

    exclusions_ready = true

    print(
        "[Grass] Road axes: ",
        road_centers,
        " | Pavement exclusions: ",
        pavement_exclusions.size()
    )

    return true


func is_excluded(p: Vector2) -> bool:
    var local := city_node.to_local(
        to_global(
            Vector3(p.x, 0.0, p.y)
        )
    )

    var point := Vector2(
        local.x,
        local.z
    )

    # Avoid areas outside the urban grid.
    if maxf(absf(point.x), absf(point.y)) > city_extent - EDGE_MARGIN:
        return true

    # Exclude vertical and horizontal streets.
    for axis in road_centers:

        if absf(point.x - axis) <= road_half_width + EDGE_MARGIN:
            return true

        if absf(point.y - axis) <= road_half_width + EDGE_MARGIN:
            return true

    # Exclude sidewalks and paved surfaces.
    for rect in pavement_exclusions:

        if rect.has_point(point):
            return true

    return false


func is_inside_allowed_region(p: Vector2) -> bool:

    var world_point := to_global(
        Vector3(p.x, 0.0, p.y)
    )

    var point := Vector2(
        world_point.x,
        world_point.z
    )

    for region in allowed_regions:

        if Geometry2D.is_point_in_polygon(
            point,
            region
        ):
            return true

    return false


func is_sparse_region(p: Vector2) -> bool:

    var world_point := to_global(
        Vector3(p.x, 0.0, p.y)
    )

    var point := Vector2(
        world_point.x,
        world_point.z
    )

    # Preserve the smaller residential regions.
    for i in range(1, allowed_regions.size()):

        if Geometry2D.is_point_in_polygon(
            point,
            allowed_regions[i]
        ):
            return false

    return Geometry2D.is_point_in_polygon(
        point,
        allowed_regions[0]
    )


func exclusion_density_at(p: Vector2) -> float:

    var world_point := to_global(
        Vector3(p.x, 0.0, p.y)
    )

    var point := Vector2(
        world_point.x,
        world_point.z
    )

    # Completely remove grass inside the polygon.
    if Geometry2D.is_point_in_polygon(
        point,
        grass_exclusion_region
    ):
        return 0.0

    var distance := INF

    for i in range(grass_exclusion_region.size()):

        var a := grass_exclusion_region[i]

        var b := grass_exclusion_region[
            (i + 1) % grass_exclusion_region.size()
        ]

        var nearest := Geometry2D.get_closest_point_to_segment(
            point,
            a,
            b
        )

        distance = minf(
            distance,
            point.distance_to(nearest)
        )

    # Gradually restore normal vegetation density.
    return smoothstep(
        0.0,
        EXCLUSION_TRANSITION,
        distance
    )


func sample_grass() -> void:
    var base := Vector2(job_key) * CHUNK_SIZE

    var p := base + Vector2(
        rng.randf(),
        rng.randf()
    ) * CHUNK_SIZE

    if maxf(absf(p.x), absf(p.y)) > CITY_LIMIT:
        return

    if not is_inside_allowed_region(p):
        return

    if is_excluded(p):
        return

    var query := PhysicsRayQueryParameters3D.create(
        to_global(Vector3(p.x, 100.0, p.y)),
        to_global(Vector3(p.x, -10.0, p.y))
    )

    query.collide_with_areas = false

    var hit := get_world_3d().direct_space_state.intersect_ray(
        query
    )

    if hit.is_empty():
        return

    var collider := hit["collider"] as Node

    # Accept only the original terrain.
    if collider == null:
        return

    if not terrain_mesh.is_ancestor_of(collider):
        return

    var normal: Vector3 = hit["normal"]

    if normal.dot(Vector3.UP) < 0.90:
        return

    var point := to_local(hit["position"])

    var s := rng.randf_range(
        0.65,
        1.09
    )

    var sparse := is_sparse_region(p)

    var scale_value := Vector3(s, s, s)

    if sparse:

        var size_variation := inverse_lerp(
            0.65,
            1.09,
            s
        )

        var height_scale := lerpf(
            0.45,
            1.70,
            pow(size_variation, 1.35)
        )

        var width_scale := lerpf(
            0.55,
            1.30,
            size_variation
        )

        scale_value = Vector3(
            width_scale,
            height_scale,
            width_scale
        )

    var lawn_preview := false

    if residential_lawn_preview:
        var world_point := to_global(
            Vector3(p.x, 0.0, p.y)
        )

        lawn_preview = (
            world_point.x >= 22.0
            and world_point.x <= 86.0
            and world_point.z >= -50.0
            and world_point.z <= 50.0
        )

    if lawn_preview:
        var size_factor := inverse_lerp(
            0.65,
            1.09,
            s
        )

        var lawn_width := lerpf(
            0.85, 1.05, size_factor
        )

        var lawn_height := lerpf(
            0.42, 0.66, size_factor
        )

        scale_value = Vector3(
            lawn_width,
            lawn_height,
            lawn_width
        )

    var basis := Basis(
        Vector3.UP,
        rng.randf_range(0.0, TAU)
    ).scaled(scale_value)

    var chunk_origin := Vector3(
        base.x,
        0.0,
        base.y
    )

    transforms.append(
        Transform3D(
            basis,
            point - chunk_origin + Vector3.UP * 0.002
        )
    )

    var grass_color := Color(
        rng.randf_range(0.78, 1.0),
        rng.randf_range(0.78, 1.0),
        rng.randf_range(0.72, 0.94)
    )

    if lawn_preview:
        grass_color = grass_color.lerp(
            Color(0.89, 0.94, 0.82),
            0.65
        )

    colors.append(grass_color)


# ========================================
# MULTIMESH RENDERING
# ========================================

    var exclusion_density := exclusion_density_at(p)

    var exclusion_random := float(
        posmod(
            hash(
                Vector3i(
                    roundi(p.x * 1000.0),
                    roundi(p.y * 1000.0),
                    7841
                )
            ),
            10000
        )
    ) / 10000.0

    if exclusion_density <= 0.0 or exclusion_random >= exclusion_density:

        transforms.pop_back()
        colors.pop_back()

        return

    if sparse:

        var density_variation := float(
            posmod(
                hash(
                    Vector2i(
                        roundi(p.x * 1000.0),
                        roundi(p.y * 1000.0)
                    )
                ),
                10000
            )
        ) / 10000.0

        # Keep approximately 84 percent.
        if density_variation > 0.84:
            transforms.pop_back()
            colors.pop_back()


func finish_chunk() -> void:
    job_active = false

    chunks[job_key] = null

    if transforms.is_empty():
        return

    var mm := MultiMesh.new()

    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = tuft_mesh

    mm.instance_count = transforms.size()

    for i in range(transforms.size()):
        mm.set_instance_transform(i, transforms[i])
        mm.set_instance_color(i, colors[i])

    var node := MultiMeshInstance3D.new()

    node.name = "Grass_%d_%d" % [
        job_key.x,
        job_key.y
    ]

    node.multimesh = mm
    node.material_override = grass_material

    node.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    node.visibility_range_end = RADIUS + 5.0
    node.extra_cull_margin = 0.2

    node.position = Vector3(
        job_key.x * CHUNK_SIZE,
        0.0,
        job_key.y * CHUNK_SIZE
    )

    add_child(node)

    chunks[job_key] = node


# ========================================
# CURVED GRASS GEOMETRY
# ========================================

func add_blade_vertex(
    st: SurfaceTool,
    point: Vector3,
    height: float
) -> void:

    st.set_uv(Vector2(0.5, height))
    st.set_normal(Vector3.UP)
    st.add_vertex(point)


func build_tuft() -> ArrayMesh:
    var st := SurfaceTool.new()

    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var blade_rng := RandomNumberGenerator.new()
    blade_rng.seed = 2026

    for i in range(5):

        var angle := (
            float(i) * TAU / 5.0
            + blade_rng.randf_range(-0.4, 0.4)
        )

        var outward := Vector3(
            cos(angle),
            0.0,
            sin(angle)
        )

        var side := Vector3(
            -outward.z,
            0.0,
            outward.x
        )

        var base := outward * blade_rng.randf_range(
            0.004,
            0.045
        )

        var height := blade_rng.randf_range(
            0.075,
            0.165
        )

        var width := blade_rng.randf_range(
            0.007,
            0.014
        )

        var middle := (
            base
            + Vector3.UP * height * 0.62
            + outward * height * 0.18
        )

        var tip := (
            base
            + Vector3.UP * height
            + outward * height * 0.49
        )

        var a := base - side * width * 0.5
        var b := base + side * width * 0.5

        var c := middle - side * width * 0.29
        var d := middle + side * width * 0.29

        add_blade_vertex(st, a, 0.0)
        add_blade_vertex(st, b, 0.0)
        add_blade_vertex(st, c, 0.62)

        add_blade_vertex(st, b, 0.0)
        add_blade_vertex(st, d, 0.62)
        add_blade_vertex(st, c, 0.62)

        add_blade_vertex(st, c, 0.62)
        add_blade_vertex(st, d, 0.62)
        add_blade_vertex(st, tip, 1.0)

    return st.commit()
