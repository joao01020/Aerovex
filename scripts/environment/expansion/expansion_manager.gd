extends Node3D

const Config = preload(
    "res://scripts/environment/expansion/expansion_config.gd"
)

const HeightProvider = preload(
    "res://scripts/environment/expansion/terrain_height_provider.gd"
)

const ChunkGenerator = preload(
    "res://scripts/environment/expansion/terrain_chunk_generator.gd"
)

var provider := HeightProvider.new()
var generator := ChunkGenerator.new()

var shared_material: Material
var shoreline_material: ShaderMaterial
var shoreline_bounds := Rect2()
var player: Node3D
var drone: Node3D

var catalog: Dictionary = {}
var loaded: Dictionary = {}

var update_timer: Timer
var initialized := false

const GRID_STEP := 4.0
const LOAD_RADIUS := 800.0
const UNLOAD_RADIUS := 1000.0
const TICK_INTERVAL := 0.25
const BUILD_BUDGET := 1

const PHYSICS_LOAD_RADIUS := 250.0
const PHYSICS_UNLOAD_RADIUS := 350.0

var regional_physics_enabled := false
var physics_bodies: Dictionary = {}


func initialize(terrain: Node3D) -> void:
    if initialized:
        return

    provider.initialize(terrain)

    var original := terrain.get_node_or_null(
        "TerrainMesh"
    ) as MeshInstance3D

    if original == null:
        push_error("[Expansion] Original terrain unavailable.")
        return

    shared_material = original.material_override

    if shared_material == null:
        push_error("[Expansion] Terrain material unavailable.")
        return

    if Config.cerrado_enabled():
        configure_biome_material()

    var world := terrain.get_parent()

    player = world.get_node_or_null("Player") as Node3D
    drone = world.get_node_or_null("Drone") as Node3D

    regional_physics_enabled = (
        "--preview-expansion-physics-lod"
        in OS.get_cmdline_user_args()
    )

    build_catalog()

    if "--preview-expansion-lake" in OS.get_cmdline_user_args():
        var lake := preload(
            "res://scripts/environment/expansion/expansion_lake.gd"
        ).new()

        lake.name = "ExpansionLake"
        add_child(lake)


    print(
        "[ExpansionPhysics] Regional mode: ",
        regional_physics_enabled
    )

    initialized = true

    process_mode = Node.PROCESS_MODE_PAUSABLE

    update_timer = Timer.new()
    update_timer.name = "ExpansionUpdateTimer"
    update_timer.wait_time = TICK_INTERVAL
    update_timer.timeout.connect(update_regions)

    add_child(update_timer)
    update_timer.start()

    print("[Expansion] World size: 4000 x 4000 m")
    print("[Expansion] Catalog chunks: ", catalog.size())
    print("[Expansion] Original terrain preserved")
    print("[Expansion] Shared terrain material enabled")


func build_axis() -> Array[float]:
    var values: Array[float] = [-Config.WORLD_HALF]

    # Align new chunks with the original terrain edges.
    for limit in [
        -Config.ORIGINAL_HALF,
        Config.ORIGINAL_HALF,
        Config.WORLD_HALF
    ]:
        var cursor := values[-1]

        while cursor < float(limit):
            cursor = minf(
                cursor + Config.CHUNK_SIZE,
                float(limit)
            )

            values.append(cursor)

    return values


func build_catalog() -> void:
    var axis := build_axis()

    for z in range(axis.size() - 1):
        for x in range(axis.size() - 1):
            var bounds := Rect2(
                Vector2(axis[x], axis[z]),
                Vector2(
                    axis[x + 1] - axis[x],
                    axis[z + 1] - axis[z]
                )
            )

            if Config.original_bounds().encloses(bounds):
                continue

            catalog[Vector2i(x, z)] = bounds


func get_observers() -> Array[Vector2]:
    var observers: Array[Vector2] = []

    if is_instance_valid(player):
        observers.append(
            Vector2(
                player.global_position.x,
                player.global_position.z
            )
        )

    if is_instance_valid(drone):
        observers.append(
            Vector2(
                drone.global_position.x,
                drone.global_position.z
            )
        )

    return observers


func distance_to_bounds(
    point: Vector2,
    bounds: Rect2
) -> float:
    var nearest := Vector2(
        clampf(
            point.x,
            bounds.position.x,
            bounds.end.x
        ),
        clampf(
            point.y,
            bounds.position.y,
            bounds.end.y
        )
    )

    return point.distance_to(nearest)


func nearest_observer_distance(
    bounds: Rect2,
    observers: Array[Vector2]
) -> float:
    var distance := INF

    for observer in observers:
        distance = minf(
            distance,
            distance_to_bounds(observer, bounds)
        )

    return distance


func update_regions() -> void:
    if not initialized:
        return

    var lake_node := get_node_or_null("ExpansionLake")

    if is_instance_valid(lake_node):
        lake_node.call("update_water_lod")

    var observers := get_observers()

    if observers.is_empty():
        return

    var started := Time.get_ticks_usec()
    var candidates: Array[Dictionary] = []

    var removed := 0
    var created := 0

    # Remove distant regions with hysteresis.
    for key in loaded.keys():
        var bounds: Rect2 = catalog[key]

        if nearest_observer_distance(
            bounds, observers
        ) > UNLOAD_RADIUS:
            var chunk := loaded[key] as Node3D

            if is_instance_valid(chunk):
                chunk.queue_free()

            physics_bodies.erase(key)
            loaded.erase(key)
            removed += 1

    # Prioritize regions nearest to either observer.
    for key in catalog:
        if loaded.has(key):
            continue

        var bounds: Rect2 = catalog[key]

        var distance := nearest_observer_distance(
            bounds,
            observers
        )

        if distance <= LOAD_RADIUS:
            candidates.append({
                "key": key,
                "distance": distance
            })

    candidates.sort_custom(
        func(a: Dictionary, b: Dictionary) -> bool:
            return float(a["distance"]) < float(b["distance"])
    )

    for index in range(
        mini(BUILD_BUDGET, candidates.size())
    ):
        var key: Vector2i = candidates[index]["key"]

        create_region(key, observers)
        created += 1

    if regional_physics_enabled:
        update_regional_physics(observers)

    if Config.profiling_enabled():
        if created > 0 or removed > 0:
            print(
                "[ExpansionProfile] Loaded: ", loaded.size(),
                " | Pending: ", candidates.size() - created,
                " | Created: ", created,
                " | Removed: ", removed,
                " | Physics chunks: ",
                physics_bodies.size() if regional_physics_enabled else loaded.size(),
                " | Update ms: ",
                float(Time.get_ticks_usec() - started) / 1000.0
            )


func create_region(
    key: Vector2i,
    observers: Array[Vector2]
) -> void:
    var bounds: Rect2 = catalog[key]

    var material := shared_material

    if shoreline_material != null:
        if shoreline_bounds.intersects(bounds, true):
            material = shoreline_material

    var chunk := generator.create_chunk(
        provider,
        bounds,
        GRID_STEP,
        material
    )

    chunk.name = "ExpansionChunk_%d_%d" % [
        key.x,
        key.y
    ]

    add_child(chunk)

    # Visual geometry and physical geometry match.
    if regional_physics_enabled:
        # Preserve the full-resolution source for physics.
        chunk.set_meta("physics_mesh", chunk.mesh)

        if nearest_observer_distance(
            bounds, observers
        ) <= PHYSICS_LOAD_RADIUS:
            activate_chunk_physics(key, chunk)
    else:
        chunk.create_trimesh_collision()

    if "--preview-expansion-lod" in OS.get_cmdline_user_args():
        apply_visual_lod(chunk)

    loaded[key] = chunk


func configure_biome_material() -> void:
    var original := shared_material as ShaderMaterial

    if original == null:
        push_warning("[ExpansionBiome] Invalid terrain material.")
        return

    var regional := ShaderMaterial.new()

    regional.shader = preload(
        "res://shaders/environment/expansion_biome.gdshader"
    )

    # Preserve original shader parameters.
    for uniform in original.shader.get_shader_uniform_list():
        var parameter := StringName(uniform["name"])

        var value = original.get_shader_parameter(
            parameter
        )

        if value != null:
            regional.set_shader_parameter(
                parameter,
                value
            )

    regional.set_shader_parameter(
        "cerrado_soil_texture",
        preload(
            "res://assets/textures/environment/park_soil/farm_soil_diff_1k.jpg"
        )
    )

    regional.set_shader_parameter(
        "southwest_city_enabled",
        Config.city_enabled()
    )

    var lake_layout = preload(
        "res://scripts/environment/expansion/expansion_lake_layout.gd"
    )

    var shoreline_enabled: bool = (
        lake_layout.enabled()
        and "--preview-lake-shoreline"
        in OS.get_cmdline_user_args()
    )

    regional.set_shader_parameter(
        "lake_shoreline_enabled",
        shoreline_enabled
    )

    regional.set_shader_parameter(
        "lake_center",
        lake_layout.CENTER
    )

    regional.set_shader_parameter(
        "lake_radius",
        lake_layout.RADIUS
    )

    print(
        "[ExpansionLake] Natural shoreline: ",
        shoreline_enabled
    )

    if shoreline_enabled and (
        "--preview-lake-shoreline-culling"
        in OS.get_cmdline_user_args()
    ):
        shoreline_material = regional.duplicate() as ShaderMaterial

        regional.set_shader_parameter(
            "lake_shoreline_enabled",
            false
        )

        var extent: Vector2 = lake_layout.RADIUS * 1.5

        shoreline_bounds = Rect2(
            lake_layout.CENTER - extent,
            extent * 2.0
        )

        print("[LakeShoreline] Regional material enabled.")

    shared_material = regional

    print("[ExpansionBiome] Regional material enabled.")
    print("[ExpansionBiome] Shared shader material: 1")
    print("[ExpansionBiome] Original terrain unchanged.")


func apply_visual_lod(chunk: MeshInstance3D) -> void:
    var original := chunk.mesh as ArrayMesh

    if original == null:
        return

    var optimized := preload(
        "res://scripts/environment/expansion/expansion_terrain_lod.gd"
    ).build(original)

    if optimized != null:
        chunk.mesh = optimized
        chunk.lod_bias = 1.0


func update_regional_physics(
    observers: Array[Vector2]
) -> void:
    var activated := 0
    var deactivated := 0

    for key in loaded:
        var bounds: Rect2 = catalog[key]
        var chunk := loaded[key] as MeshInstance3D

        if not is_instance_valid(chunk):
            continue

        var distance := nearest_observer_distance(
            bounds, observers
        )

        if physics_bodies.has(key):
            if distance > PHYSICS_UNLOAD_RADIUS:
                deactivate_chunk_physics(key)
                deactivated += 1
        elif distance <= PHYSICS_LOAD_RADIUS:
            activate_chunk_physics(key, chunk)
            activated += 1

    if Config.profiling_enabled():
        if activated > 0 or deactivated > 0:
            print(
                "[ExpansionPhysics] Active: ",
                physics_bodies.size(),
                " | Activated: ", activated,
                " | Deactivated: ", deactivated,
                " | Visual chunks: ", loaded.size()
            )


func activate_chunk_physics(
    key: Vector2i,
    chunk: MeshInstance3D
) -> void:
    if physics_bodies.has(key):
        return

    var mesh := chunk.get_meta(
        "physics_mesh", chunk.mesh
    ) as Mesh

    if mesh == null:
        return

    var shape := mesh.create_trimesh_shape()

    if shape == null:
        return

    var body := StaticBody3D.new()
    body.name = "RegionalTerrainPhysics"

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)
    chunk.add_child(body)

    physics_bodies[key] = body


func deactivate_chunk_physics(key: Vector2i) -> void:
    if not physics_bodies.has(key):
        return

    var body := physics_bodies[key] as StaticBody3D

    if is_instance_valid(body):
        body.queue_free()

    physics_bodies.erase(key)
