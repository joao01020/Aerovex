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


func _ready() -> void:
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


    generate_terrain()

    if "--disable-grass" not in OS.get_cmdline_user_args():
        var grass = preload(
            "res://scripts/environment/vegetation/grass_generator.gd"
        ).new()

        grass.name = "GrassGenerator"

        add_child(grass)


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

    surface.generate_normals()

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

    visual.create_trimesh_collision()

    if "--disable-terrain-chunks" not in OS.get_cmdline_user_args():
        create_render_chunks(visual, mesh, material)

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
    var chunks := TerrainChunkBuilder.build(
        mesh,
        terrain_size,
        render_chunk_size
    )

    if chunks.is_empty():
        return

    var container := Node3D.new()
    container.name = "TerrainRenderChunks"
    add_child(container)

    var triangle_count := 0

    for index in range(chunks.size()):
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
