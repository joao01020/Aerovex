extends Node3D

const TerrainChunkBuilder = preload(
    "res://scripts/environment/terrain/terrain_chunk_builder.gd"
)

@export var render_chunk_size: float = 200.0

const OverpassLayout = preload(
    "res://scripts/environment/infrastructure/railway_overpass_layout.gd"
)



const AvenueLayout = preload(
    "res://scripts/environment/infrastructure/western_avenue_layout.gd"
)

const RailwayLayout = preload(
    "res://scripts/environment/railway/railway_layout.gd"
)


const LaboratoryLayout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const SubwayLayout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)

const SubstationLayout = preload(
    "res://scripts/environment/infrastructure/substation_layout.gd"
)

var substation_height: float = 0.0

const RoadLayout = preload(
    "res://scripts/environment/infrastructure/road_layout.gd"
)

const RoadProfile = preload(
    "res://scripts/environment/infrastructure/road_profile.gd"
)

var road_profiles: Dictionary = {}
var overpass_profile: RoadProfile

const RiverLayout = preload(
    "res://scripts/environment/infrastructure/river_layout.gd"
)

@export var terrain_size: float = 1000.0
@export var resolution: int = 250
@export var terrain_seed: int = 2026

var noise := FastNoiseLite.new()

signal startup_terrain_finished
var startup_terrain_complete := false
var startup_incremental := false
var startup_slice_usec: int = 0


func _startup_checkpoint() -> void:
    if not startup_incremental:
        return
    if Time.get_ticks_usec() - startup_slice_usec >= 6000:
        await get_tree().process_frame
        startup_slice_usec = Time.get_ticks_usec()


func _ready() -> void:
    var startup := get_node_or_null("/root/StartupController")
    startup_incremental = startup != null and bool(startup.call("use_incremental_startup"))
    startup_slice_usec = Time.get_ticks_usec()
    noise.seed = terrain_seed
    noise.frequency = 0.012
    noise.fractal_octaves = 3

    for index in [0, 1, 3]:
        var profile := RoadProfile.new()

        var crest := 2.0

        if index == 1:
            crest = 4.0

        profile.generate(
            RoadLayout.create_curve(index),
            0.006,
            AvenueLayout.SURFACE_HEIGHT,
            crest
        )

        road_profiles[index] = profile

    overpass_profile = RoadProfile.new()
    overpass_profile.generate(
        OverpassLayout.create_curve(),
        AvenueLayout.SURFACE_HEIGHT,
        AvenueLayout.SURFACE_HEIGHT,
        OverpassLayout.DECK_HEIGHT
    )

    substation_height = get_base_height(
        SubstationLayout.CENTER.x,
        SubstationLayout.CENTER.z
    )


    await generate_terrain()

    if "--disable-grass" not in OS.get_cmdline_user_args():
        var grass = preload(
            "res://scripts/environment/vegetation/grass_generator.gd"
        ).new()

        grass.name = "GrassGenerator"

        add_child(grass)

    startup_terrain_complete = true
    if startup_incremental:
        startup.call("report_city_progress", 33.0, "Preparando o terreno...")
    startup_terrain_finished.emit()


func get_base_height(x: float, z: float) -> float:
    var hills := 0.0

    hills += hill(x, z, 155.0, -140.0, 40.0, 65.0)
    hills += hill(x, z, -160.0, 140.0, 24.0, 70.0)
    hills += hill(x, z, 170.0, 160.0, 18.0, 55.0)

    var irregularity := noise.get_noise_2d(x, z) * 5.0

    var adjusted_z := z

    if z < 0.0:
        adjusted_z = minf(0.0, z + 12.0)

    var distance_from_city := maxf(absf(x), absf(adjusted_z))
    var blend := smoothstep(90.0, 140.0, distance_from_city)

    var original_height := (hills + irregularity) * blend

    return RiverLayout.shape_height(x, z, original_height)


func get_height(x: float, z: float) -> float:
    var height := SubstationLayout.shape_height(
        x,
        z,
        get_base_height(x, z),
        substation_height
    )

    if x > -86.0:
        return height

    var position := Vector2(x, z)

    if x >= -255.0 and x <= -80.0 and absf(z) <= 110.0:
        for route_index in road_profiles:
            var profile: RoadProfile = road_profiles[route_index]

            height = profile.shape_terrain(
                position,
                height,
                RoadLayout.ROAD_WIDTH * 0.5,
                route_index == 1
            )

    height = AvenueLayout.shape_height(x, z, height)
    height = shape_overpass_terrain(x, z, height)
    return RailwayLayout.shape_height(x, height)


func hill(
    x: float,
    z: float,
    center_x: float,
    center_z: float,
    height: float,
    radius: float
) -> float:
    var dx := x - center_x
    var dz := z - center_z
    var distance_squared := dx * dx + dz * dz

    return height * exp(
        -distance_squared / (2.0 * radius * radius)
    )


func terrain_color(height: float) -> Color:
    var low := Color("#65764d")
    var high := Color("#8b8d76")

    return low.lerp(
        high,
        clampf(height / 40.0, 0.0, 1.0)
    )


func generate_terrain() -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var step := terrain_size / float(resolution)
    var half := terrain_size / 2.0

    for z in range(resolution + 1):
        if startup_incremental:
            await _startup_checkpoint()
        for x in range(resolution + 1):
            var px := float(x) * step - half
            var pz := float(z) * step - half
            var height := get_height(px, pz)

            surface.set_uv(Vector2(px / 90.0, pz / 90.0))
            surface.add_vertex(Vector3(px, height, pz))

    var laboratory_enabled := (
        "--enable-laboratory" in OS.get_cmdline_user_args()
    )

    var stride := resolution + 1

    for z in range(resolution):
        if startup_incremental:
            await _startup_checkpoint()
        for x in range(resolution):
            var cell := Rect2(
                Vector2(float(x) * step - half, float(z) * step - half),
                Vector2(step, step)
            )

            if SubwayLayout.intersects_entrance(cell):
                continue

            if laboratory_enabled and LaboratoryLayout.intersects_entrance(cell):
                continue

            var a := z * stride + x
            var b := a + 1
            var c := a + stride
            var d := c + 1

            surface.add_index(a)
            surface.add_index(b)
            surface.add_index(c)

            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(c)

    await _startup_checkpoint()
    surface.generate_normals()

    await _startup_checkpoint()
    var mesh := surface.commit()

    var material := preload(
        "res://assets/materials/environment/terrain.tres"
    ).duplicate() as ShaderMaterial

    material.set_shader_parameter(
        "distribution_texture",
        preload("res://assets/textures/environment/terrain_distribution.png")
    )

    material.set_shader_parameter(
        "distribution_world_size",
        terrain_size
    )

    var visual := MeshInstance3D.new()
    visual.name = "TerrainMesh"
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    await _startup_checkpoint()
    visual.create_trimesh_collision()

    # Preserve physics and separate the visual terrain from asphalt.
    if "--benchmark-original-terrain" not in OS.get_cmdline_user_args():
        mesh = await _build_urban_render_mesh(mesh, step)
        visual.mesh = mesh

    if "--disable-terrain-chunks" not in OS.get_cmdline_user_args():
        await create_render_chunks(visual, mesh, material)

    print("[Terrain] Size: ", terrain_size, " meters")
    print("[Terrain] Triangles: ", resolution * resolution * 2)


func shape_overpass_terrain(
    x: float,
    z: float,
    original_height: float
) -> float:
    if x < -490.0 or x > -215.0:
        return original_height

    if z < 150.0 or z > 370.0:
        return original_height

    return overpass_profile.shape_terrain(
        Vector2(x, z),
        original_height,
        OverpassLayout.WIDTH * 0.5,
        true
    )


func get_road_profile(index: int) -> RoadProfile:
    return road_profiles[index]


func get_overpass_profile() -> RoadProfile:
    return overpass_profile


func create_render_chunks(
    original: MeshInstance3D,
    mesh: ArrayMesh,
    material: Material
) -> void:
    var startup_tree: SceneTree = get_tree() if startup_incremental else null
    var chunks := await TerrainChunkBuilder.build(
        mesh,
        terrain_size,
        render_chunk_size,
        startup_tree
    )

    if chunks.is_empty():
        return

    var container := Node3D.new()
    container.name = "TerrainRenderChunks"
    add_child(container)

    var triangle_count := 0

    for index in range(chunks.size()):
        await _startup_checkpoint()
        var chunk := MeshInstance3D.new()
        chunk.name = "TerrainChunk_%03d" % index
        chunk.mesh = chunks[index]

        if "--enable-terrain-lod" in OS.get_cmdline_user_args():
            chunk.mesh = create_terrain_lod(chunks[index])
        chunk.material_override = material
        chunk.cast_shadow = original.cast_shadow

        container.add_child(chunk)

        var arrays := chunks[index].surface_get_arrays(0)
        var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        triangle_count += int(indices.size() / 3.0)

    original.hide()

    print(
        "[Terrain] Render chunks: ", chunks.size(),
        " | Triangles: ", triangle_count
    )


func create_terrain_lod(source: ArrayMesh) -> ArrayMesh:
    var bounds := source.get_aabb()

    # Preserve urban geometry and infrastructure corridors.
    if bounds.position.x <= 200.0 and bounds.end.x >= -300.0:
        return source

    var importer := ImporterMesh.new()

    importer.add_surface(
        Mesh.PRIMITIVE_TRIANGLES,
        source.surface_get_arrays(0)
    )

    importer.generate_lods(60.0, 0.0, [])

    var optimized := importer.get_mesh()

    if optimized == null:
        return source

    var lod_count: int = importer.get_surface_lod_count(0)

    print(
        "[TerrainLOD] Bounds: ", bounds,
        " | Levels: ", lod_count
    )

    return optimized

# Separate the existing visual terrain from urban road surfaces.
# Executed only during world generation.
func _build_urban_render_mesh(
    original: ArrayMesh,
    grid_step: float
) -> ArrayMesh:

    const CLEARANCE := 0.25

    var layout = preload(
        "res://scripts/environment/layout/organic_residential_layout.gd"
    )

    var paved_areas: Array[Rect2] = [
        Rect2(-86.0, -86.0, 108.0, 172.0),
        Rect2(22.0, -86.0, 64.0, 36.0),
        Rect2(22.0, 50.0, 64.0, 36.0)
    ]

    var segments: Array[Vector4] = []

    var junctions: Array[Vector2] = [
        Vector2(48.0, -29.0),
        Vector2(64.0, 32.0),
        Vector2(76.0, -18.0)
    ]

    var radius := maxf(
        layout.ROAD_WIDTH * 0.5,
        4.0
    )

    var padding := grid_step * sqrt(2.0)
    var feather := grid_step

    var road_bounds := Rect2(
        junctions[0],
        Vector2.ZERO
    )

    for index in range(layout.ROUTES.size()):
        var points = layout.get_road_samples(index)

        for i in range(points.size() - 1):
            var a := Vector2(
                points[i].x,
                points[i].z
            )

            var b := Vector2(
                points[i + 1].x,
                points[i + 1].z
            )

            if a.distance_squared_to(b) < 0.000001:
                continue

            segments.append(
                Vector4(a.x, a.y, b.x, b.y)
            )

            road_bounds = road_bounds.expand(a)
            road_bounds = road_bounds.expand(b)

    for junction in junctions:
        road_bounds = road_bounds.expand(junction)

    road_bounds = road_bounds.grow(
        radius + padding + feather
    )

    var arrays := original.surface_get_arrays(0)

    var vertices: PackedVector3Array = (
        arrays[Mesh.ARRAY_VERTEX]
    )

    var modified := 0

    for i in range(vertices.size()):
        if startup_incremental and i % 256 == 0:
            await _startup_checkpoint()
        var vertex := vertices[i]

        var point := Vector2(
            vertex.x,
            vertex.z
        )

        var distance: float = INF

        for area in paved_areas:
            var dx := maxf(
                0.0,
                maxf(
                    area.position.x - point.x,
                    point.x - area.end.x
                )
            )

            var dz := maxf(
                0.0,
                maxf(
                    area.position.y - point.y,
                    point.y - area.end.y
                )
            )

            distance = minf(
                distance,
                Vector2(dx, dz).length()
            )

        if distance > padding and road_bounds.has_point(point):
            for segment in segments:
                var a := Vector2(segment.x, segment.y)
                var b := Vector2(segment.z, segment.w)

                var closest := Geometry2D.get_closest_point_to_segment(
                    point, a, b
                )

                distance = minf(
                    distance,
                    maxf(
                        0.0,
                        point.distance_to(closest) - radius
                    )
                )

            for junction in junctions:
                distance = minf(
                    distance,
                    maxf(
                        0.0,
                        point.distance_to(junction) - radius
                    )
                )

        if distance >= padding + feather:
            continue

        var weight := 1.0 - smoothstep(
            padding,
            padding + feather,
            distance
        )

        var target := minf(
            vertex.y,
            -CLEARANCE
        )

        var corrected := lerpf(
            vertex.y,
            target,
            weight
        )

        if corrected < vertex.y:
            vertex.y = corrected
            vertices[i] = vertex
            modified += 1

    arrays[Mesh.ARRAY_VERTEX] = vertices

    var result := ArrayMesh.new()

    result.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    print("[UrbanTerrain] Corrected vertices: ", modified)
    print("[UrbanTerrain] Asphalt clearance: ", CLEARANCE)
    print("[UrbanTerrain] Original collision preserved.")

    return result
