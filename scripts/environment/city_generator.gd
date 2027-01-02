extends Node3D


const LaboratoryLayout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const SubwayLayout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)

const IndustrialStorage = preload(
    "res://scripts/environment/buildings/industrial/industrial_storage.gd"
)

const PowerGridGenerator = preload(
    "res://scripts/environment/infrastructure/power_grid_generator.gd"
)

const ResidentialGraffiti = preload("res://scripts/environment/buildings/residential/residential_graffiti.gd")

const StreamingChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const SpatialBatcher = preload(
    "res://scripts/world/streaming/spatial_batcher.gd"
)

@export var spatial_batching_enabled: bool = true
@export var streaming_chunk_config: StreamingChunkConfig = StreamingChunkConfig.new()

const CityStreamingController = preload(
    "res://scripts/world/streaming/city_streaming_controller.gd"
)

var city_streaming_controller: CityStreamingController

var spatial_batcher := SpatialBatcher.new()
var shared_glass_material: ShaderMaterial



const CityMapData = preload(
    "res://scripts/navigation/city_map_data.gd"
)

const BuildingGenerator = preload(
    "res://scripts/environment/buildings/building_generator.gd"
)

const ReconnaissanceBuilding = preload(
    "res://scripts/environment/buildings/reconnaissance_building.gd"
)

const RECONNAISSANCE_POSITION := Vector3(-42.5, 0, -29.5)

const VegetationGenerator = preload(
    "res://scripts/environment/vegetation/vegetation_generator.gd"
)

var vegetation_generator: VegetationGenerator

var building_generator: RefCounted

const MAX_BUILDING_BEACONS: int = 8

var rooftop_antennas: Array[Dictionary] = []

@export var city_seed: int = 2026
@export var blocks: int = 5
@export var block_size: float = 28.0
@export var road_width: float = 8.0
@export var min_height: float = 12.0
@export var max_height: float = 30.0

var rng := RandomNumberGenerator.new()
var window_transforms: Array[Transform3D] = []

var small_commercial_glass_groups: Array[Dictionary] = []
var glass_transforms: Array[Transform3D] = []
var glass_colors: Array[Color] = []

var box_transforms: Array[Transform3D] = []
var box_colors: Array[Color] = []
var building_concrete_transforms: Array[Transform3D] = []
var building_concrete_colors: Array[Color] = []
var roof_tiles_transforms: Array[Transform3D] = []
var roof_tiles_colors: Array[Color] = []
var facade_panels_transforms: Array[Transform3D] = []
var facade_panels_colors: Array[Color] = []
var industrial_wall_transforms: Array[Transform3D] = []
var industrial_wall_colors: Array[Color] = []
var industrial_gate_transforms: Array[Transform3D] = []
var industrial_gate_colors: Array[Color] = []
var pavement_transforms: Array[Transform3D] = []


var building_colors: Array[Color] = [
    Color("#626973"),
    Color("#8b9299"),
    Color("#b0b4b8"),
    Color("#474f59"),
    Color("#a69b8d")
]

signal startup_generation_finished
var startup_generation_complete := false
const STARTUP_FRAME_BUDGET_USEC := 6000
var startup_checkpoint_usec: int = 0
var startup_checkpoints_enabled: bool = false


func _ready() -> void:
    var startup := get_node_or_null("/root/StartupController")
    startup_checkpoints_enabled = (
        startup != null and bool(startup.call("use_incremental_startup"))
    )

    if startup_checkpoints_enabled:
        print("[StartupCity] Incremental generation enabled")
        var terrain := get_node_or_null("../Terrain")
        if terrain != null and not bool(terrain.get("startup_terrain_complete")):
            await terrain.startup_terrain_finished

    startup_checkpoint_usec = Time.get_ticks_usec()


    get_viewport().use_occlusion_culling = (
        "--disable-occlusion-culling" not in OS.get_cmdline_user_args()
    )

    print(
        "[City] Occlusion culling: ",
        get_viewport().use_occlusion_culling
    )

    if "--disable-spatial-batching" in OS.get_cmdline_user_args():
        spatial_batching_enabled = false

    print("[City] Spatial batching: ", spatial_batching_enabled)

    rng.seed = city_seed
    building_generator = BuildingGenerator.new(
        self,
        city_seed
    )
    create_asphalt_surface()
    await startup_render_checkpoint()

    vegetation_generator = VegetationGenerator.new()
    vegetation_generator.name = "Vegetation"
    add_child(vegetation_generator)
    await startup_render_checkpoint()

    await generate_city()
    report_startup_progress(38.0)
    await startup_render_checkpoint()
    PowerGridGenerator.new().generate(
        self, residential_details.power_connections
    )
    create_urban_vegetation()
    await startup_render_checkpoint()
    var bench_generator := preload("res://scripts/environment/infrastructure/bench_generator.gd").new()
    await bench_generator.generate(self)
    await startup_render_checkpoint()

    if not startup_checkpoints_enabled:
        call_deferred("_spawn_marcos")
    vegetation_generator.print_summary()
    create_windows_batch()
    await startup_render_checkpoint()
    create_residential_windows_batch()
    await startup_render_checkpoint()
    await create_roads()

    preload(
        "res://scripts/environment/layout/urban_roundabout_generator.gd"
    ).new().generate(self)
    await startup_render_checkpoint()

    if (
        "--disable-traffic-region-batching" not in OS.get_cmdline_user_args()
        and "--disable-signal-batching" not in OS.get_cmdline_user_args()
    ):
        var traffic_root := get_node_or_null("TrafficLights") as Node3D

        if traffic_root != null:
            preload(
                "res://scripts/environment/infrastructure/traffic_light.gd"
            ).batch_static_regions(traffic_root)

    var road_extension := preload(
        "res://scripts/environment/infrastructure/road_extension.gd"
    ).new()
    await road_extension.generate(self)
    await startup_render_checkpoint()
    preload(
        "res://scripts/environment/infrastructure/electrical_substation.gd"
    ).new().generate(self)
    await startup_render_checkpoint()

    create_building_beacons()
    await startup_render_checkpoint()
    residential_details.print_summary()
    create_boxes_batch()
    await startup_render_checkpoint()
    create_pavement_batch()
    await startup_render_checkpoint()
    create_nightclub_outdoor()
    if not startup_checkpoints_enabled:
        call_deferred("_spawn_industrial_pump_audio")
        call_deferred("_spawn_nightclub_music")
        call_deferred("_spawn_ambulance_ambience")
        call_deferred("_spawn_residential_shower_audio")
        call_deferred("_spawn_residential_tv_audio")
        call_deferred("_spawn_isabela")
        call_deferred("_spawn_lucas")
    await startup_render_checkpoint()
    create_building_concrete_batch()
    await startup_render_checkpoint()
    create_roof_tiles_batch()
    await startup_render_checkpoint()
    create_residential_bricks_batch()
    await startup_render_checkpoint()
    create_residential_concrete_batch()
    await startup_render_checkpoint()

    if "--disable-foundation-ao" not in OS.get_cmdline_user_args():
        foundation_ao.generate(self)
    create_facade_panels_batch()
    await startup_render_checkpoint()
    create_industrial_wall_batch()
    await startup_render_checkpoint()
    create_industrial_gate_batch()
    await startup_render_checkpoint()
    residential_doors.create_batches()

    residential_walkways.build(self)
    await startup_render_checkpoint()
    residential_details.create_meter_batches()
    await startup_render_checkpoint()
    create_glass_batch()
    await startup_render_checkpoint()

    var wildlife := preload(
        "res://scripts/animals/wildlife_generator.gd"
    ).new()
    wildlife.name = "Wildlife"
    add_child(wildlife)
    await startup_render_checkpoint()

    var vehicles := preload(
        "res://scripts/environment/vehicles/vehicle_generator.gd"
    ).new()
    vehicles.name = "Vehicles"
    add_child(vehicles)
    await startup_render_checkpoint()

    preload(
        "res://scripts/environment/props/manhole_generator.gd"
    ).new().generate(self)
    await startup_render_checkpoint()

    preload(
        "res://scripts/environment/props/trash_bag_generator.gd"
    ).new().generate(self)
    await startup_render_checkpoint()

    # Keep the original deferred spawn order. During staged startup,
    # run each after scene entry and yield between expensive operations.
    var deferred_methods: Array[String] = [
        "_spawn_marcos",
        "_spawn_industrial_pump_audio",
        "_spawn_nightclub_music",
        "_spawn_ambulance_ambience",
        "_spawn_residential_shower_audio",
        "_spawn_residential_tv_audio",
        "_spawn_isabela",
        "_spawn_lucas"
    ]
    if "--enable-world-streaming" in OS.get_cmdline_user_args():
        deferred_methods.append("_initialize_world_streaming")

    for method in deferred_methods:
        if startup_checkpoints_enabled:
            await startup_render_checkpoint(true)
            call(method)
        elif method == "_initialize_world_streaming":
            call_deferred(method)

    startup_generation_complete = true
    startup_generation_finished.emit()
    if startup_checkpoints_enabled:
        print("[StartupCity] Generation complete")


func _initialize_world_streaming() -> void:
    if not spatial_batching_enabled:
        print("[CityStreaming] Spatial batching required")
        return

    if is_instance_valid(city_streaming_controller):
        return

    var world := get_parent()

    if not is_instance_valid(world):
        return

    var player := world.get_node_or_null("Player") as Node3D
    var drone := world.get_node_or_null("Drone") as Node3D

    if not is_instance_valid(player):
        print("[CityStreaming] Player unavailable")
        return

    if not is_instance_valid(drone):
        print("[CityStreaming] Drone unavailable")
        return

    var controller := CityStreamingController.new()
    controller.name = "CityStreamingController"
    controller.visual_handoff_enabled = (
        "--enable-visual-handoff" in OS.get_cmdline_user_args()
    )
    controller.unloading_enabled = (
        "--enable-world-unloading" in OS.get_cmdline_user_args()
    )
    controller.prediction_enabled = (
        "--enable-world-prediction" in OS.get_cmdline_user_args()
    )

    controller.hlod_enabled = (
        "--enable-world-hlod" in OS.get_cmdline_user_args()
    )

    add_child(controller)

    if not controller.initialize(
        self,
        streaming_chunk_config,
        player,
        drone
    ):
        print("[CityStreaming] Initialization failed")
        controller.queue_free()
        return

    city_streaming_controller = controller

    print("[CityStreaming] Experimental integration enabled")


var residential_brick_positions: Array[Vector3] = []
var residential_bricks_transforms: Array[Transform3D] = []
var residential_bricks_colors: Array[Color] = []

var residential_concrete_positions: Array[Vector3] = []
var residential_concrete_transforms: Array[Transform3D] = []
var residential_concrete_colors: Array[Color] = []


const ResidentialDetails = preload(
    "res://scripts/environment/buildings/residential_details.gd"
)

var residential_details: ResidentialDetails

const ResidentialDoors = preload(
    "res://scripts/environment/buildings/residential/residential_doors.gd"
)

var residential_doors: ResidentialDoors


const ResidentialLayout = preload(
    "res://scripts/environment/buildings/residential/residential_layout.gd"
)

var residential_layout: ResidentialLayout


func select_residential_brick_houses() -> void:
    residential_brick_positions.clear()
    residential_concrete_positions.clear()

    var candidates: Array[Vector3] = []
    var spacing := block_size + road_width
    var center := float(blocks - 1) / 2.0
    var middle := floori(float(blocks) / 2.0)

    for x in range(middle + 1, blocks):
        for z in range(1, blocks - 1):
            var origin := Vector3(
                (float(x) - center) * spacing,
                0.0,
                (float(z) - center) * spacing
            )

            for bx in range(2):
                for bz in range(2):
                    var position_value := origin + Vector3(
                        (float(bx) - 0.5) * 13.0,
                        0.0,
                        (float(bz) - 0.5) * 13.0
                    )

                    if position_value.distance_to(
                        Vector3(29.5, 0, -6.5)
                    ) >= 0.1:
                        if preload(
                            "res://scripts/environment/layout/organic_residential_layout.gd"
                        ).can_place_house(position_value):
                            candidates.append(position_value)

    residential_details = ResidentialDetails.new(self, city_seed)
    residential_details.select_houses(candidates)

    residential_doors = ResidentialDoors.new(self, city_seed)
    residential_doors.assign_houses(candidates)

    residential_layout = ResidentialLayout.new(city_seed)
    residential_layout.assign_houses(candidates)
    residential_layout.print_summary()


    var selection_rng := RandomNumberGenerator.new()
    selection_rng.seed = city_seed + 58321

    for i in range(candidates.size() - 1, 0, -1):
        var j := selection_rng.randi_range(0, i)
        var temporary := candidates[i]
        candidates[i] = candidates[j]
        candidates[j] = temporary

    var count := roundi(candidates.size() * 0.10)

    for i in range(count):
        residential_brick_positions.append(candidates[i])

    var concrete_count := mini(
        roundi(candidates.size() * 0.20),
        candidates.size() - count
    )

    for i in range(count, count + concrete_count):
        residential_concrete_positions.append(candidates[i])

    print(
        "[ResidentialConcrete] Selected houses: ",
        concrete_count, "/", candidates.size()
    )

    print(
        "[ResidentialBricks] Selected houses: ",
        count, "/", candidates.size()
    )


func generate_city() -> void:
    select_residential_brick_houses()
    var spacing := block_size + road_width
    var center := float(blocks - 1) / 2.0
    var middle := floori(float(blocks) / 2.0)

    for x in range(blocks):
        for z in range(blocks):

            var startup_block_time := Time.get_ticks_msec()
            if startup_checkpoints_enabled:
                var completed := x * blocks + z
                report_startup_progress(33.0 + 5.0 * float(completed) / float(maxi(1, blocks * blocks)))

            await startup_render_checkpoint()
            var origin := Vector3(
                (float(x) - center) * spacing,
                0.0,
                (float(z) - center) * spacing
            )

            var organic_residential := (
                x > middle and z > 0 and z < blocks - 1
            )

            if not organic_residential:
                await create_pavement(origin, x == middle and z == middle)
                await startup_render_checkpoint()

            if x == middle and z == middle:
                continue

            if z == 0:
                create_industrial_block(origin)
            elif z == blocks - 1:
                create_park_block(origin, x)
            elif x > middle:
                await create_residential_block(origin)
            else:
                await create_commercial_block(origin)

            var startup_elapsed := (
                Time.get_ticks_msec() - startup_block_time
            )

            if not startup_checkpoints_enabled and startup_elapsed >= 40:
                print(
                    "[StartupBlock] X=", x,
                    " Z=", z,
                    " | Time: ", startup_elapsed, " ms"
                )



func create_commercial_block(origin: Vector3) -> void:
    for bx in range(2):
        for bz in range(2):
            await startup_render_checkpoint()
            var offset := Vector3(
                (float(bx) - 0.5) * 13.0,
                0.0,
                (float(bz) - 0.5) * 13.0
            )

            var building_position := origin + offset

            if "--restore-selected-buildings" not in OS.get_cmdline_user_args():
                if (
                    building_position.is_equal_approx(Vector3(6.5, 0, 42.5))
                    or building_position.is_equal_approx(Vector3(-65.5, 0, 29.5))
                ):
                    building_generator.skip_building(min_height, max_height)

                    print(
                        "[BuildingRemoval] Lot cleared: ",
                        building_position
                    )

                    continue

            if building_position.distance_to(RECONNAISSANCE_POSITION) < 0.1:
                create_reconnaissance_building(building_position)
                continue

            create_building(building_position)


func create_residential_block(origin: Vector3) -> void:
    for bx in range(2):
        for bz in range(2):
            await startup_render_checkpoint()
            var offset := Vector3(
                (float(bx) - 0.5) * 13.0,
                0.0,
                (float(bz) - 0.5) * 13.0
            )

            var house_position := origin + offset

            if house_position.distance_to(
                    Vector3(29.5, 0, -6.5)
            ) < 0.1:
                    continue

            if preload(
                "res://scripts/environment/layout/organic_residential_layout.gd"
            ).can_place_house(house_position):
                create_house(house_position)


const ResidentialGenerator = preload(
    "res://scripts/environment/buildings/residential/residential_generator.gd"
)

const ResidentialRoof = preload(
    "res://scripts/environment/buildings/residential/residential_roof.gd"
)

var residential_generator := ResidentialGenerator.new()

var residential_walkways = preload(
    "res://scripts/environment/layout/residential_walkway_generator.gd"
).new()
var residential_roof := ResidentialRoof.new()


func create_house(origin: Vector3) -> void:
    var first_window := residential_window_glass.size()
    var width := rng.randf_range(7.0, 9.0)
    var depth := rng.randf_range(7.0, 9.0)
    var height := rng.randf_range(3.0, 4.5)

    var colors: Array[Color] = [
        Color("#d5c3a5"),
        Color("#d9d6ce"),
        Color("#b9c5bd"),
        Color("#c9a99b")
    ]

    var color := colors[
        rng.randi_range(0, colors.size() - 1)
    ]


    var style := residential_layout.get_style(origin)

    var volumes := residential_generator.create_plan(
        style, width, height, depth
    )

    var antenna_position := Vector3.ZERO
    var highest_roof := -INF
    var chimney_position := Vector3.ZERO
    var highest_chimney_roof := -INF
    var antenna_rng := RandomNumberGenerator.new()
    antenna_rng.seed = hash(origin) + city_seed + 91371

    for index in range(volumes.size()):
        var offset: Vector3 = volumes[index]["offset"]
        var size_value: Vector3 = volumes[index]["size"]
        var base := origin + offset

        create_residential_volume(
            origin, base, size_value, color
        )

        var roof_type := ResidentialRoof.Type.FLAT
        var pitch := 25.0

        match style:
            ResidentialLayout.Style.TRADITIONAL:
                roof_type = ResidentialRoof.Type.HIP
                pitch = 28.0

            ResidentialLayout.Style.SHED_ROOF:
                roof_type = ResidentialRoof.Type.SHED
                pitch = 15.0

            ResidentialLayout.Style.SIMPLE:
                roof_type = ResidentialRoof.Type.GABLE

            ResidentialLayout.Style.L_SHAPED:
                roof_type = ResidentialRoof.Type.GABLE

        if style != ResidentialLayout.Style.TWO_STORY or index > 0:
            create_architectural_roof(
                base, size_value, roof_type, pitch,
                origin, color
            )

            var local_x := antenna_rng.randf_range(
                -size_value.x * 0.2,
                size_value.x * 0.2
            )

            var local_z := antenna_rng.randf_range(
                -size_value.z * 0.2,
                size_value.z * 0.2
            )

            var roof_height := residential_roof.get_surface_height(
                roof_type,
                size_value.x,
                size_value.z,
                pitch,
                local_x,
                local_z
            )

            var candidate := base + Vector3(
                local_x,
                size_value.y + roof_height - 0.025,
                local_z
            )

            if candidate.y > highest_roof:
                highest_roof = candidate.y
                antenna_position = candidate

            var chimney_x := size_value.x * 0.28
            var chimney_z := size_value.z * 0.22

            var chimney_height := residential_roof.get_surface_height(
                roof_type,
                size_value.x,
                size_value.z,
                pitch,
                chimney_x,
                chimney_z
            )

            var chimney_candidate := base + Vector3(
                chimney_x,
                size_value.y + chimney_height,
                chimney_z
            )

            if chimney_candidate.y > highest_chimney_roof:
                highest_chimney_roof = chimney_candidate.y
                chimney_position = chimney_candidate


        var outage_first_window := residential_window_glass.size()
        create_architectural_openings(
            base, size_value, index == 0
        )
        for window_index in range(outage_first_window, residential_window_glass.size()):
            residential_window_houses.append(origin)

        if index == 0:
            ResidentialGraffiti.generate(self, origin, base, size_value)

            if origin.distance_to(Vector3(42.5, 0, 6.5)) < 0.1:
                preload(
                    "res://scripts/environment/buildings/residential/residential_fence.gd"
                ).new().generate(self, origin, base.x)

            residential_doors.generate(
                origin, base, size_value
            )

            var has_fence := (
                origin.distance_to(
                    Vector3(42.5, 0, 6.5)
                ) < 0.1
            )

            residential_walkways.register_entrance(
                origin,
                base,
                size_value,
                has_fence
            )

            residential_details.generate_power_meter(
                origin,
                base,
                size_value
            )

    var house_windows: Array[int] = []
    for window_index in range(first_window, residential_window_glass.size()):
        house_windows.append(window_index)
    residential_house_windows[origin] = house_windows

    if highest_chimney_roof > -INF:
        residential_details.generate_roof_chimney(
            origin, chimney_position
        )

    if highest_roof > -INF:
        residential_details.generate_roof_antenna(
            origin, antenna_position
        )


func create_residential_volume(
    house_origin: Vector3,
    base: Vector3,
    size_value: Vector3,
    color: Color
) -> void:

    var AccessibleHome = preload(
        "res://scripts/environment/buildings/residential/residential_accessible_home.gd"
    )

    if AccessibleHome.matches(house_origin):
        AccessibleHome.build(self, base, size_value, color)
        return

    const RESIDENTIAL_FOUNDATION_EXTENSION := 0.23

    var wall_size := size_value

    var wall_center := base + Vector3(
        0, size_value.y * 0.5 + 0.2, 0
    )

    # Extend ground-floor walls into the terrain.
    # Preserve roof, windows, doors and upper floors.
    if is_equal_approx(base.y, house_origin.y):
        wall_size.y += RESIDENTIAL_FOUNDATION_EXTENSION
        wall_center.y -= RESIDENTIAL_FOUNDATION_EXTENSION * 0.5

    foundation_ao.register_volume(
        wall_center,
        wall_size,
        true
    )

    create_box(
        wall_center,
        wall_size,
        color,
        true
    )

    if residential_brick_positions.has(house_origin):
        residential_bricks_transforms.append(
            box_transforms.pop_back()
        )
        box_colors.pop_back()
        residential_bricks_colors.append(Color.WHITE)

    elif residential_concrete_positions.has(house_origin):
        residential_concrete_transforms.append(
            box_transforms.pop_back()
        )
        box_colors.pop_back()
        residential_concrete_colors.append(Color.WHITE)


func create_architectural_roof(
    base: Vector3,
    size_value: Vector3,
    roof_type: int,
    pitch: float,
    house_origin: Vector3,
    color: Color
) -> void:

    if roof_type == ResidentialRoof.Type.FLAT:
        create_roof_tiles(
            base + Vector3(0, size_value.y + 0.45, 0),
            Vector3(
                size_value.x + 0.6,
                0.5,
                size_value.z + 0.6
            ),
            Color.WHITE
        )
        return

    var extension_mesh := residential_roof.create_wall_extension(
        roof_type,
        size_value.x,
        size_value.z,
        pitch
    )

    var extension := MeshInstance3D.new()
    extension.name = "ResidentialWallExtension"
    extension.mesh = extension_mesh

    if residential_brick_positions.has(house_origin):
        extension.material_override = preload(
            "res://assets/materials/environment/residential_bricks.tres"
        )
    elif residential_concrete_positions.has(house_origin):
        extension.material_override = preload(
            "res://assets/materials/environment/residential_concrete.tres"
        )
    else:
        var wall_material := StandardMaterial3D.new()
        wall_material.albedo_color = color
        wall_material.roughness = 0.85
        extension.material_override = wall_material

    extension.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(extension)
    extension.position = base + Vector3(
        0, size_value.y + 0.2, 0
    )

    extension.create_convex_collision()

    var mesh := residential_roof.create_mesh(
        roof_type,
        size_value.x,
        size_value.z,
        pitch
    )

    var visual := MeshInstance3D.new()
    visual.name = "ResidentialSlopedRoof"
    visual.mesh = mesh
    visual.material_override = preload(
        "res://assets/materials/environment/roof_tiles.tres"
    )
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)

    visual.position = base + Vector3(
        0, size_value.y + 0.38, 0
    )

    visual.create_trimesh_collision()


func create_architectural_openings(
    base: Vector3,
    size_value: Vector3,
    ground_floor: bool
) -> void:

    var width := size_value.x
    var depth := size_value.z

    var window_offsets: Array[float] = [0.0]

    if width >= 5.0:
        window_offsets = [-width * 0.28, width * 0.28]
    elif ground_floor:
        window_offsets.clear()

    for offset in window_offsets:
        add_residential_window(
            base + Vector3(
                offset, 1.9, -depth * 0.5 - 0.02
            ),
            PI
        )

        add_residential_window(
            base + Vector3(
                offset, 1.9, depth * 0.5 + 0.02
            ),
            0.0
        )



const DataCenter = preload(
    "res://scripts/environment/buildings/industrial/data_center.gd"
)


const IndustrialFactory = preload(
    "res://scripts/environment/buildings/industrial/industrial_factory.gd"
)


func create_industrial_block(origin: Vector3) -> void:
    var height := rng.randf_range(5.0, 8.0)

    if is_cleared_northern_plot(origin):
        print("[UrbanCleanup] Industrial lot cleared: ", origin)
        return


    if (
        "--enable-laboratory" in OS.get_cmdline_user_args()
        and origin.distance_to(LaboratoryLayout.POSITION) < 0.1
    ):
        var laboratory := preload(
            "res://scripts/environment/laboratory/laboratory_generator.gd"
        ).new()

        laboratory.name = "UndergroundLaboratory"
        laboratory.position = origin
        add_child(laboratory)

        print("[Laboratory] Facility generated at: ", origin)
        return

    if origin.distance_to(DataCenter.POSITION) < 0.1:
        if "--restore-data-center" in OS.get_cmdline_user_args():
            DataCenter.new().generate(self, origin)
        else:
            print("[UrbanCleanup] Data center removed: ", origin)

        return

    if origin.distance_to(IndustrialStorage.STORAGE_POSITION) < 0.1:
        IndustrialStorage.new().generate(self, origin)
        return

    if origin.distance_to(IndustrialFactory.FACTORY_POSITION) < 0.1:
        create_industrial_wall(
            origin + Vector3(0, 2.7, 0),
            Vector3(16, 5, 12),
            Color.WHITE
        )

        create_industrial_wall(
            origin + Vector3(0, 5.45, 0),
            Vector3(16.4, 0.5, 12.4),
            Color.WHITE
        )

        for i in range(2):
            var gate_x := (float(i) - 0.5) * 7.0

            create_industrial_gate(
                origin + Vector3(gate_x, 2.0, 6.04),
                Vector3(4.2, 3.6, 0.08),
                Color.WHITE
            )

        IndustrialFactory.new().generate(
            self, origin, 5.7
        )

        print("[FactoryV3] Compact warehouse: 16x12x5")
        return

    IndustrialFactory.new().generate(
        self, origin, height + 0.7
    )

    create_industrial_wall(
        origin + Vector3(0, height / 2.0 + 0.2, 0),
        Vector3(22, height, 19),
        Color.WHITE
    )

    create_industrial_wall(
        origin + Vector3(0, height + 0.45, 0),
        Vector3(23, 0.5, 20),
        Color.WHITE
    )

    for i in range(3):
        var x := (float(i) - 1.0) * 6.0

        create_industrial_gate(
            origin + Vector3(x, 2.2, -9.54),
            Vector3(4.5, 4.0, 0.08),
            Color.WHITE
        )

        for row in range(8):
            create_box(
                origin + Vector3(
                    x,
                    0.5 + float(row) * 0.5,
                    -9.59
                ),
                Vector3(4.4, 0.04, 0.03),
                Color("#68747e"),
                false
            )


const FootballCourt = preload(
    "res://scripts/environment/infrastructure/football_court.gd"
)


func create_park_block(origin: Vector3, park_index: int) -> void:

    if park_index == FootballCourt.PARK_INDEX:
        if origin.is_equal_approx(Vector3(72.0, 0.0, 72.0)):
            print("[SouthernCleanup] Football lot removed.")
            return

    if (
        is_cleared_southern_plot(origin)
    ):
        # Preserve the original city RNG sequence.
        for i in range(4):
            rng.randf_range(2.5, 3.5)

        print("[UrbanCleanup] Southern park removed: ", origin)
        return

    create_park_ground(origin)
    if park_index == FootballCourt.PARK_INDEX:
        FootballCourt.new().generate(self, origin)
    else:
        create_park_path(origin)

    var positions: Array[Vector2] = []

    match park_index:
        1:
            positions = [
                Vector2(-10.0, -10.0),
                Vector2(-6.5, -8.0),
                Vector2(-10.5, -4.5),
                Vector2(10.0, 9.5),
                Vector2(4.5, 11.0),
                Vector2(6.5, -9.0)
            ]
        2:
            positions = [
                Vector2(-10.0, 9.5),
                Vector2(-3.0, 4.5),
                Vector2(8.0, -10.0),
                Vector2(11.0, -6.0),
                Vector2(5.5, -4.0)
            ]

    # Keep vegetation independent from city generation.
    var saved_rng_state := rng.state
    rng.seed = 2026 + park_index * 7919

    for offset in positions:
        create_tree(origin + Vector3(offset.x, 0.0, offset.y))

    rng.state = saved_rng_state

    # Preserve the original city RNG sequence.
    for i in range(4):
        rng.randf_range(2.5, 3.5)


func create_urban_vegetation() -> void:
    var positions: Array[Vector3] = [
        # Central plaza
        Vector3(-9.5, 0.0, -8.0),
        Vector3(-5.0, 0.0, -5.0),
        Vector3(-10.0, 0.0, 1.5),
        Vector3(10.0, 0.0, 9.5),
        Vector3(3.5, 0.0, -10.0),
        Vector3(9.5, 0.0, -3.0),
        Vector3(-10.0, 0.0, 9.5),
        Vector3(4.0, 0.0, 3.5),

        # Residential sidewalks
        Vector3(22.8, 0.0, -29.2),
        Vector3(57.630, 0.0, -20.197),
        Vector3(71.490, 0.0, 6.636),

    ]

    var saved_rng_state := rng.state
    rng.seed = 82731

    var plaza_positions: Array[Vector3] = []

    for position_value in positions:
        if absf(position_value.x) < 14.0 and absf(position_value.z) < 14.0:
            plaza_positions.append(position_value)
            create_tree(position_value, "oiti")
        else:
            if (
                position_value.is_equal_approx(
                    Vector3(22.8, 0.0, -29.2)
                )
                or position_value.is_equal_approx(
                    Vector3(57.630, 0.0, -20.197)
                )
                or position_value.is_equal_approx(
                    Vector3(71.490, 0.0, 6.636)
                )
            ):
                create_tree(position_value, "ipe_amarelo")
            else:
                create_urban_tree_bed(position_value)
                create_tree(position_value)

    preload(
        "res://scripts/environment/vegetation/plaza_tree_beds.gd"
    ).new().generate(self, plaza_positions)

    create_tree(
        Vector3(58.890, 0.140, -43.130),
        "pitangueira"
    )

    rng.state = saved_rng_state


func create_urban_tree_bed(origin: Vector3) -> void:
    var mesh := PlaneMesh.new()
    mesh.size = Vector2(1.5, 1.5)
    mesh.material = preload(
        "res://assets/materials/environment/park_ground.tres"
    )

    var visual := MeshInstance3D.new()
    visual.name = "UrbanTreeBed"
    visual.mesh = mesh
    visual.position = origin + Vector3(0.0, 0.205, 0.0)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)


func create_tree(
    origin: Vector3,
    species: String = "jacaranda"
) -> void:
    var height := rng.randf_range(2.5, 3.5)

    if vegetation_generator != null:
        if vegetation_generator.create_tree(origin, height, species):
            return

    create_box(
        origin + Vector3(0, height / 2.0 + 0.2, 0),
        Vector3(0.45, height, 0.45),
        Color("#6b5037"),
        true
    )

    create_box(
        origin + Vector3(0, height + 0.5, 0),
        Vector3(3.0, 2.5, 3.0),
        Color("#416b38"),
        true
    )

    create_box(
        origin + Vector3(0, height + 2.0, 0),
        Vector3(2.0, 1.5, 2.0),
        Color("#527e42"),
        true
    )


func create_building(origin: Vector3) -> void:
    var first_glass := glass_transforms.size()

    building_generator.call(
        "generate",
        origin,
        min_height,
        max_height
    )

    # The bank, landmark towers and nightclub retain separate profiles.
    var complex = preload("res://scripts/environment/buildings/commercial/commercial_complex.gd")
    var tower = preload("res://scripts/environment/buildings/commercial/commercial_tower.gd")

    if (
        origin == complex.POSITION
        or tower.TOWERS.has(origin)
        or origin.is_equal_approx(Vector3(6.5, 0, 29.5))
    ):
        return

    if glass_transforms.size() > first_glass:
        small_commercial_glass_groups.append({
            "origin": origin,
            "start": first_glass,
            "end": glass_transforms.size()
        })


func add_window(pos: Vector3, angle: float) -> void:
    window_transforms.append(
        Transform3D(Basis(Vector3.UP, angle), pos)
    )

func create_windows_batch() -> void:
    var mesh := QuadMesh.new()
    mesh.size = Vector2(1.1, 1.4)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#29465c")
    material.metallic = 0.0
    material.roughness = 0.8
    mesh.material = material

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityWindowsBatch",
            mesh,
            window_transforms,
            [],
            streaming_chunk_config
        )
        assert(count == window_transforms.size())
        return

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = window_transforms.size()

    for i in range(window_transforms.size()):
        batch.set_instance_transform(i, window_transforms[i])

    var visual := MultiMeshInstance3D.new()
    visual.multimesh = batch
    visual.name = "CityWindowsBatch"
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )
    add_child(visual)

func create_roads() -> void:
    var spacing := block_size + road_width
    var center := float(blocks - 1) / 2.0
    var extent := center * spacing + block_size / 2.0
    var park_road := (center - 0.5) * spacing
    var half_road := road_width / 2.0

    var marking_width := 0.18
    var marking_length := 3.0
    var marking_height := 0.002
    var marking_spacing := 6.0
    var marking_color := Color("#f4d34f")
    var intersection_margin := 3.4

    var road_centers: Array[float] = []

    for i in range(blocks - 1):
        road_centers.append(
            (float(i) - center + 0.5) * spacing
        )

    var horizontal_end := road_centers[0] - half_road
    var vertical_road := road_centers[2]
    var vertical_start := park_road + half_road

    for road in road_centers:
        var p := -extent + marking_length / 2.0

        while p + marking_length / 2.0 <= extent:
            var inside_intersection := false

            for crossing in road_centers:
                var clearance := (
                    half_road
                    + marking_length / 2.0
                    + intersection_margin
                )

                if absf(p - crossing) < clearance:
                    inside_intersection = true
                    break

            if not inside_intersection:
                var worn_vertical := (
                    is_equal_approx(road, vertical_road)
                    and p + marking_length / 2.0 > vertical_start
                )

                var worn_horizontal := (
                    is_equal_approx(road, park_road)
                    and p - marking_length / 2.0 < horizontal_end
                )

                if not worn_vertical and not (
                    road > 22.0 and absf(p) < 50.0
                ) and not is_pedestrian_street(road, p) and not is_urban_cleanup_point(Vector3(road, 0, p)):
                    create_box(
                        Vector3(road, 0.015, p),
                        Vector3(marking_width, marking_height, marking_length),
                        marking_color,
                        false
                    )

                if not worn_horizontal and not (
                    p > 22.0 and absf(road) < 50.0
                ) and not is_urban_cleanup_point(Vector3(p, 0, road)):
                    create_box(
                        Vector3(p, 0.015, road),
                        Vector3(marking_length, marking_height, marking_width),
                        marking_color,
                        false
                    )

            p += marking_spacing

    create_worn_road_segment(
        -extent, horizontal_end, park_road, true
    )

    create_worn_road_segment(
        vertical_start, extent, vertical_road, false
    )

    if "--preview-western-expansion" in OS.get_cmdline_user_args():
        var expansion = preload(
            "res://scripts/environment/layout/western_expansion_layout.gd"
        )

        var generator = preload(
            "res://scripts/environment/layout/urban_road_generator.gd"
        ).new()

        for route in expansion.get_expansion_routes():
            generator.generate(self, route, 6.5)

        print("[UrbanExpansion] Western connections generated.")

    await startup_render_checkpoint()
    create_northern_road(extent)

    preload(
        "res://scripts/environment/infrastructure/bridge_generator.gd"
    ).new().generate(self)

    await startup_render_checkpoint()
    create_pedestrian_streets()

    await startup_render_checkpoint()
    create_crosswalks(road_centers)

    await startup_render_checkpoint()
    preload("res://scripts/environment/infrastructure/traffic_light_generator.gd").new().generate(self)
    preload("res://scripts/environment/infrastructure/traffic_sign_generator.gd").new().generate(self)

    print("[Roads] Worn access segments: 2")


func create_crosswalks(road_centers: Array[float]) -> void:
    var stripe_width := 0.45
    var stripe_gap := 0.45
    var crossing_depth := 3.0
    var curb_margin := 0.4

    var stripe_count := floori(
        (road_width - curb_margin * 2.0 + stripe_gap)
        / (stripe_width + stripe_gap)
    )

    var total_width := (
        float(stripe_count) * stripe_width
        + float(stripe_count - 1) * stripe_gap
    )

    var crossing_offset := (
        road_width * 0.5
        + crossing_depth * 0.5
        + 0.2
    )

    var crossing_count := (
        road_centers.size() * road_centers.size() * 4
    )

    var clean_transforms: Array[Transform3D] = []
    var worn_transforms: Array[Transform3D] = []
    var worn_indices: Array[int] = []

    var paint_rng := RandomNumberGenerator.new()
    paint_rng.seed = 82731

    var candidates: Array[int] = []

    for i in range(crossing_count):
        candidates.append(i)

    for i in range(candidates.size() - 1, 0, -1):
        var j := paint_rng.randi_range(0, i)
        var temporary := candidates[i]
        candidates[i] = candidates[j]
        candidates[j] = temporary

    var worn_count := roundi(crossing_count * 0.10)

    for i in range(worn_count):
        worn_indices.append(candidates[i])

    var crossing_index := 0

    for road_x in road_centers:
        for road_z in road_centers:
            for direction in range(4):
                var crossing_z := road_z

                if direction == 0:
                    crossing_z -= crossing_offset
                elif direction == 1:
                    crossing_z += crossing_offset

                if direction < 2 and is_pedestrian_street(
                    road_x, crossing_z
                ):
                    crossing_index += 1
                    continue

                if road_x > 22.0:
                    crossing_index += 1
                    continue

                if (
                    is_equal_approx(road_x, 18.0)
                    and absf(road_z) < 50.0
                    and direction == 3
                ):
                    crossing_index += 1
                    continue

                var worn := worn_indices.has(crossing_index)

                for stripe in range(stripe_count):
                    var offset := (
                        -total_width * 0.5
                        + stripe_width * 0.5
                        + float(stripe)
                        * (stripe_width + stripe_gap)
                    )

                    var position_value := Vector3.ZERO
                    var angle := 0.0

                    match direction:
                        0:
                            position_value = Vector3(
                                road_x + offset,
                                0.018,
                                road_z - crossing_offset
                            )
                        1:
                            position_value = Vector3(
                                road_x + offset,
                                0.018,
                                road_z + crossing_offset
                            )
                        2:
                            position_value = Vector3(
                                road_x - crossing_offset,
                                0.018,
                                road_z + offset
                            )
                            angle = PI * 0.5
                        3:
                            position_value = Vector3(
                                road_x + crossing_offset,
                                0.018,
                                road_z + offset
                            )
                            angle = PI * 0.5

                    if worn and paint_rng.randf() < 0.5:
                        angle += PI

                    if is_urban_cleanup_point(position_value):
                        continue

                    var transform_value := Transform3D(
                        Basis(Vector3.UP, angle),
                        position_value
                    )

                    if worn:
                        worn_transforms.append(transform_value)
                    else:
                        clean_transforms.append(transform_value)

                crossing_index += 1

    var clean_material := StandardMaterial3D.new()
    clean_material.albedo_color = Color("#deddd4")
    clean_material.roughness = 1.0

    var worn_material := preload(
        "res://assets/materials/environment/crosswalk_paint.tres"
    ).duplicate() as StandardMaterial3D

    worn_material.vertex_color_use_as_albedo = false

    create_crosswalk_batch(
        "CleanCrosswalkBatch",
        clean_transforms,
        clean_material,
        stripe_width,
        crossing_depth
    )

    create_crosswalk_batch(
        "WornCrosswalkBatch",
        worn_transforms,
        worn_material,
        stripe_width,
        crossing_depth
    )

    print(
        "[Crosswalks] Clean: ", crossing_count - worn_count,
        " | Worn: ", worn_count,
        " | Stripes: ",
        clean_transforms.size() + worn_transforms.size()
    )


func create_crosswalk_batch(
    batch_name: String,
    transforms: Array[Transform3D],
    material: Material,
    stripe_width: float,
    crossing_depth: float
) -> void:
    if transforms.is_empty():
        return

    var mesh := PlaneMesh.new()
    mesh.size = Vector2(stripe_width, crossing_depth)
    mesh.material = material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for i in range(transforms.size()):
        batch.set_instance_transform(i, transforms[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)


func create_worn_road_segment(
    start: float,
    end: float,
    road: float,
    horizontal: bool
) -> void:
    # Legacy worn-road visual removed.
    # Base road surface remains unchanged.
    pass



func create_box(
    position_value: Vector3,
    size_value: Vector3,
    color: Color,
    collision: bool
) -> void:
    var transform_value := Transform3D(
        Basis.IDENTITY.scaled(size_value),
        position_value
    )

    box_transforms.append(transform_value)
    box_colors.append(color)

    if not collision:
        return

    var body := StaticBody3D.new()
    add_child(body)
    body.position = position_value

    var shape := BoxShape3D.new()
    shape.size = size_value

    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)


func create_boxes_batch() -> void:
    if box_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE

    var material := StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.roughness = 0.85

    mesh.material = material

    if (
        "--enable-distance-details" in OS.get_cmdline_user_args()
        and spatial_batching_enabled
        and streaming_chunk_config != null
        and streaming_chunk_config.is_valid()
    ):
        create_distance_batches(mesh)
        box_transforms.clear()
        box_colors.clear()
        return

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityGeometryBatch",
            mesh,
            box_transforms,
            box_colors,
            get_render_batch_config()
        )
        assert(count == box_transforms.size())
        box_transforms.clear()
        box_colors.clear()
        return

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    batch.mesh = mesh
    batch.instance_count = box_transforms.size()

    for i in range(box_transforms.size()):
        batch.set_instance_transform(
            i,
            box_transforms[i]
        )

        batch.set_instance_color(
            i,
            box_colors[i]
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "CityGeometryBatch"
    visual.multimesh = batch

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    print(
        "[City] Batched geometry: ",
        box_transforms.size(),
        " instances"
    )

    box_transforms.clear()
    box_colors.clear()



func create_distance_batches(mesh: Mesh) -> void:
    var groups: Array[Dictionary] = [
        {"name": "CityGeometryBatch", "distance": 0.0},
        {"name": "CitySmallDetailBatch", "distance": 80.0},
        {"name": "CityFineDetailBatch", "distance": 45.0}
    ]

    for group in groups:
        var transforms: Array[Transform3D] = []
        var colors: Array[Color] = []
        group["transforms"] = transforms
        group["colors"] = colors

    for index in range(box_transforms.size()):
        var pose := box_transforms[index]
        var dimensions := pose.basis.get_scale().abs()

        var largest := maxf(
            dimensions.x,
            maxf(dimensions.y, dimensions.z)
        )

        var group_index := 0

        if largest <= 0.30:
            group_index = 2
        elif largest <= 0.80:
            group_index = 1

        groups[group_index]["transforms"].append(pose)
        groups[group_index]["colors"].append(box_colors[index])

    var total := 0

    for group in groups:
        var first_child := get_child_count()

        var count := spatial_batcher.create_world_batches(
            self,
            group["name"],
            mesh,
            group["transforms"],
            group["colors"],
            streaming_chunk_config
        )

        var distance: float = group["distance"]

        if distance > 0.0:
            for index in range(first_child, get_child_count()):
                var visual := get_child(index) as MultiMeshInstance3D

                if visual == null:
                    continue

                visual.visibility_range_end = distance
                visual.visibility_range_end_margin = 8.0

        total += count

        print(
            "[DistanceDetails] ", group["name"],
            " | Instances: ", count,
            " | Range: ", distance
        )

    assert(total == box_transforms.size())


func create_glass(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    glass_transforms.append(
        Transform3D(
            Basis.IDENTITY.scaled(size_value),
            position_value
        )
    )

    glass_colors.append(color)


func create_glass_batch() -> void:
    if glass_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE

    var material := ShaderMaterial.new()

    material.shader = preload(
        "res://assets/shaders/building_glass_simple.gdshader"
    )

    mesh.material = material
    shared_glass_material = material

    # Disable commercial window activity.
    small_commercial_glass_groups.clear()

    set_meta("commercial_pair_count", 0)
    set_meta(
        "commercial_window_positions",
        PackedVector3Array()
    )

    print("[Glass] Lightweight commercial material enabled.")
    print("[Glass] Commercial window activity disabled.")

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "ReflectiveGlassBatch",
            mesh,
            glass_transforms,
            glass_colors,
            get_render_batch_config()
        )
        assert(count == glass_transforms.size())
        glass_transforms.clear()
        glass_colors.clear()
        return

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    batch.mesh = mesh
    batch.instance_count = glass_transforms.size()

    for i in range(glass_transforms.size()):
        batch.set_instance_transform(
            i,
            glass_transforms[i]
        )

        batch.set_instance_color(
            i,
            glass_colors[i]
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "ReflectiveGlassBatch"
    visual.multimesh = batch

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    print(
        "[Glass] Reflective instances: ",
        glass_transforms.size()
    )

    glass_transforms.clear()
    glass_colors.clear()


func get_map_data(startup_tree: SceneTree = null) -> CityMapData:
    var data := CityMapData.new(
        blocks,
        block_size,
        road_width
    )

    var geometry = preload(
        "res://scripts/navigation/world_map_geometry.gd"
    ).new()

    await geometry.collect(self, startup_tree)
    data.world_surfaces = geometry.surfaces

    var terrain := get_parent().get_node_or_null("Terrain") as Node3D

    if terrain != null:
        var terrain_map = preload(
            "res://scripts/navigation/terrain_map.gd"
        ).new()

        await terrain_map.generate(terrain, startup_tree)
        data.terrain_map_texture = terrain_map.texture
        data.terrain_map_bounds = terrain_map.bounds

    print("[WorldMap] Surfaces collected: ", data.world_surfaces.size())

    return data


func create_reconnaissance_building(origin: Vector3) -> void:
    building_generator.call(
        "skip_building",
        min_height,
        max_height
    )

    var building := ReconnaissanceBuilding.new()
    building.name = "ReconnaissanceBuilding"
    building.position = origin + Vector3(0, 0.2, 0)
    add_child(building)


func get_glass_material() -> ShaderMaterial:
    return shared_glass_material


func create_asphalt_surface() -> void:
    var commercial_area := Rect2(
        Vector2(-86.0, -86.0),
        Vector2(108.0, 172.0)
    )

    var sections := SubwayLayout.subtract_entrance(commercial_area)

    if (
        true
        and "--enable-laboratory" not in OS.get_cmdline_user_args()
    ):
        sections = preload(
            "res://scripts/environment/layout/urban_surface_clip.gd"
        ).subtract_from_sections(
            sections,
            Rect2(-86.0, -86.0, 64.0, 28.0)
        )


    if "--enable-laboratory" in OS.get_cmdline_user_args():
        var laboratory_sections: Array[Rect2] = []

        for section in sections:
            laboratory_sections.append_array(
                LaboratoryLayout.subtract_entrance(section)
            )

        sections = laboratory_sections

    # Southern continuous asphalt cleanup.
    sections = preload(
        "res://scripts/environment/layout/urban_surface_clip.gd"
    ).subtract_from_sections(
        sections,
        Rect2(-86.0, 58.0, 172.0, 28.0)
    )

    for i in range(sections.size()):
        var section := sections[i]
        var center := section.get_center()

        create_asphalt_section(
            "CommercialAsphalt%d" % i,
            section.size,
            Vector3(center.x, 0.005, center.y)
        )

    create_asphalt_section(
        "IndustrialAsphalt",
        Vector2(64.0, 36.0),
        Vector3(54.0, 0.005, -68.0)
    )

    var park_sections: Array[Rect2] = [
        Rect2(22.0, 50.0, 64.0, 36.0)
    ]

    park_sections = preload(
        "res://scripts/environment/layout/urban_surface_clip.gd"
    ).subtract_from_sections(
        park_sections,
        Rect2(-86.0, 58.0, 172.0, 28.0)
    )

    for i in range(park_sections.size()):
        var section := park_sections[i]
        var center := section.get_center()

        create_asphalt_section(
            "ParkAsphalt%d" % i,
            section.size,
            Vector3(center.x, 0.005, center.y)
        )
    preload(
        "res://scripts/environment/layout/organic_road_generator.gd"
    ).new().generate(self)


func create_asphalt_section(
    surface_name: String,
    size_value: Vector2,
    position_value: Vector3
) -> void:
    var mesh := PlaneMesh.new()
    mesh.size = size_value

    var visual := MeshInstance3D.new()
    visual.name = surface_name
    visual.mesh = mesh
    visual.position = position_value
    visual.material_override = preload(
        "res://assets/materials/environment/asphalt_weathered.tres"
    )

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)


var parking_pavement_index: int = -1
var parking_pavement_count: int = 0
var parking_original_pavement: Transform3D = Transform3D.IDENTITY


func create_pavement(origin: Vector3, is_plaza: bool = false) -> void:
    if not is_plaza and is_cleared_southern_plot(origin):
        print("[UrbanCleanup] Southern pavement removed: ", origin)
        return


    if is_cleared_northern_plot(origin):
        print("[UrbanCleanup] Pavement removed: ", origin)
        return


    if (
        true
        and not is_plaza
        and origin.is_equal_approx(Vector3(-72.0, 0.0, -36.0))
    ):
        preload(
            "res://scripts/environment/layout/urban_plot_generator.gd"
        ).new().generate(self, origin)
        return


    var corner_geometry = preload(
        "res://scripts/environment/layout/urban_corner_geometry.gd"
    )

    if corner_geometry.affects_block(origin):
        preload(
            "res://scripts/environment/layout/urban_sidewalk_generator.gd"
        ).new().generate(self, origin)
        return


    if (
        "--disable-advanced-construction" not in OS.get_cmdline_user_args()
        and Vector2(origin.x, origin.z).distance_to(
            Vector2(-72.0, 0.0)
        ) < 0.1
    ):
        await create_advanced_construction_site()


    if (
        "--disable-construction-site" not in OS.get_cmdline_user_args()
        and Vector2(origin.x, origin.z).distance_to(
            Vector2(-36.0, 0.0)
        ) < 0.1
    ):
        create_marked_construction_site()

    if (
        "--enable-laboratory" in OS.get_cmdline_user_args()
        and origin.distance_to(LaboratoryLayout.POSITION) < 0.1
    ):
        create_laboratory_pavement(origin)
        return

    if (
        not is_plaza
        and "--disable-commercial-parking" not in OS.get_cmdline_user_args()
        and Vector2(origin.x, origin.z).distance_to(
            Vector2(0.0, -36.0)
        ) < 0.1
        and is_equal_approx(block_size, 28.0)
    ):
        create_commercial_parking_pavement(origin)
        return

    var size_value := Vector3(block_size, 0.2, block_size)
    var position_value := origin + Vector3(0, 0.1, 0)

    if is_plaza:
        preload(
            "res://scripts/environment/infrastructure/parking_generator.gd"
        ).new().generate(self, origin, block_size)
        return
    else:
        pavement_transforms.append(
            Transform3D(
                Basis.IDENTITY.scaled(size_value),
                position_value
            )
        )

    var body := StaticBody3D.new()
    add_child(body)
    body.position = position_value

    var shape := BoxShape3D.new()
    shape.size = size_value

    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)




func create_commercial_parking_pavement(origin: Vector3) -> void:
    var parking = preload(
        "res://scripts/environment/infrastructure/commercial_parking.gd"
    ).new()

    var sections: Array[Rect2] = parking.get_pavement_sections(block_size)

    parking_pavement_index = pavement_transforms.size()
    parking_pavement_count = sections.size()

    parking_original_pavement = Transform3D(
        Basis.from_scale(Vector3(block_size, 0.2, block_size)),
        origin + Vector3(0, 0.1, 0)
    )

    var body := StaticBody3D.new()
    body.name = "CommercialParkingPavement"
    add_child(body)
    body.position = origin

    for section in sections:
        var center := section.get_center()

        var size := Vector3(
            section.size.x,
            0.2,
            section.size.y
        )

        var local_position := Vector3(center.x, 0.1, center.y)

        pavement_transforms.append(
            Transform3D(
                Basis.from_scale(size),
                origin + local_position
            )
        )

        var shape := BoxShape3D.new()
        shape.size = size

        var collider := CollisionShape3D.new()
        collider.shape = shape
        collider.position = local_position

        body.add_child(collider)

    parking.generate(self, origin, block_size)

    print("[CommercialParking] Pavement access cutouts: 2")


func create_laboratory_pavement(origin: Vector3) -> void:
    var area := Rect2(
        Vector2(origin.x, origin.z) - Vector2.ONE * block_size * 0.5,
        Vector2.ONE * block_size
    )

    var sections := LaboratoryLayout.subtract_entrance(area)

    for section in sections:
        var center := section.get_center()
        var size_value := Vector3(
            section.size.x, 0.2, section.size.y
        )
        var position_value := Vector3(
            center.x, 0.1, center.y
        )

        pavement_transforms.append(
            Transform3D(
                Basis.IDENTITY.scaled(size_value),
                position_value
            )
        )

        var body := StaticBody3D.new()
        body.name = "LaboratoryPavement"
        add_child(body)
        body.position = position_value

        var shape := BoxShape3D.new()
        shape.size = size_value

        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)

    print("[Laboratory] Pavement sections: ", sections.size())


func create_pavement_batch() -> void:
    if pavement_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/concrete_worn.tres"
    )

    var colors: Array[Color] = []

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityPavementBatch",
            mesh,
            pavement_transforms,
            colors,
            streaming_chunk_config
        )
        assert(count == pavement_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.mesh = mesh
        batch.instance_count = pavement_transforms.size()

        for i in range(pavement_transforms.size()):
            batch.set_instance_transform(
                i,
                pavement_transforms[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityPavementBatch"
        visual.multimesh = batch
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )
        add_child(visual)

    print(
        "[Pavement] Batched surfaces: ",
        pavement_transforms.size()
    )

    var detail_transforms := pavement_transforms.duplicate()

    if parking_pavement_index >= 0:
        for i in range(parking_pavement_count):
            detail_transforms.remove_at(parking_pavement_index)

        detail_transforms.insert(
            parking_pavement_index,
            parking_original_pavement
        )

    set_meta(
        "grass_pavement_transforms",
        detail_transforms.duplicate()
    )

    if "--disable-street-details" not in OS.get_cmdline_user_args():

        preload(
            "res://scripts/environment/infrastructure/street_detail_generator.gd"
        ).new().generate(
            self,
            detail_transforms
        )

    pavement_transforms.clear()


var park_ground_mesh: PlaneMesh


func create_park_ground(origin: Vector3) -> void:
    if park_ground_mesh == null:
        park_ground_mesh = PlaneMesh.new()
        park_ground_mesh.size = Vector2(26.0, 26.0)
        park_ground_mesh.material = preload(
            "res://assets/materials/environment/park_ground.tres"
        )

    var visual := MeshInstance3D.new()
    visual.name = "ParkGround"
    visual.mesh = park_ground_mesh
    visual.position = origin + Vector3(0, 0.26, 0)
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)


var foundation_ao := preload(
    "res://scripts/environment/effects/foundation_ao_generator.gd"
).new()


func create_building_concrete(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    foundation_ao.register_volume(
        position_value,
        size_value,
        false
    )

    create_box(position_value, size_value, color, true)

    building_concrete_transforms.append(
        box_transforms.pop_back()
    )

    building_concrete_colors.append(
        box_colors.pop_back()
    )

    if "--disable-occlusion-culling" not in OS.get_cmdline_user_args():
        create_building_occluder(position_value, size_value)


func create_building_occluder(
    position_value: Vector3,
    size_value: Vector3
) -> void:
    if minf(size_value.x, minf(size_value.y, size_value.z)) <= 1.0:
        return

    var shape := BoxOccluder3D.new()
    shape.size = size_value - Vector3.ONE * 0.2

    var occluder := OccluderInstance3D.new()
    occluder.name = "BuildingOccluder"
    occluder.occluder = shape
    occluder.position = position_value

    add_child(occluder)



func create_building_concrete_batch() -> void:
    if building_concrete_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/building_concrete.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityBuildingConcreteBatch",
            mesh,
            building_concrete_transforms,
            building_concrete_colors,
            streaming_chunk_config
        )

        assert(count == building_concrete_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = building_concrete_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                building_concrete_transforms[i]
            )
            batch.set_instance_color(
                i,
                building_concrete_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityBuildingConcreteBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[BuildingConcrete] Batched volumes: ",
        building_concrete_transforms.size()
    )

    building_concrete_transforms.clear()
    building_concrete_colors.clear()


func create_roof_tiles(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    create_box(position_value, size_value, color, true)

    roof_tiles_transforms.append(
        box_transforms.pop_back()
    )

    roof_tiles_colors.append(
        box_colors.pop_back()
    )


func create_roof_tiles_batch() -> void:
    if roof_tiles_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/roof_tiles.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityRoofTilesBatch",
            mesh,
            roof_tiles_transforms,
            roof_tiles_colors,
            streaming_chunk_config
        )

        assert(count == roof_tiles_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = roof_tiles_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                roof_tiles_transforms[i]
            )
            batch.set_instance_color(
                i,
                roof_tiles_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityRoofTilesBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[RoofTiles] Batched volumes: ",
        roof_tiles_transforms.size()
    )

    roof_tiles_transforms.clear()
    roof_tiles_colors.clear()


func create_facade_panels(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    create_box(position_value, size_value, color, false)

    facade_panels_transforms.append(
        box_transforms.pop_back()
    )

    facade_panels_colors.append(
        box_colors.pop_back()
    )


func create_facade_panels_batch() -> void:
    if facade_panels_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/facade_panels.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityFacadePanelsBatch",
            mesh,
            facade_panels_transforms,
            facade_panels_colors,
            streaming_chunk_config
        )

        assert(count == facade_panels_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = facade_panels_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                facade_panels_transforms[i]
            )
            batch.set_instance_color(
                i,
                facade_panels_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityFacadePanelsBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[FacadePanels] Batched volumes: ",
        facade_panels_transforms.size()
    )

    facade_panels_transforms.clear()
    facade_panels_colors.clear()


func create_industrial_wall(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    create_box(position_value, size_value, color, true)

    industrial_wall_transforms.append(
        box_transforms.pop_back()
    )

    industrial_wall_colors.append(
        box_colors.pop_back()
    )


func create_industrial_wall_batch() -> void:
    if industrial_wall_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/industrial_wall.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityIndustrialWallBatch",
            mesh,
            industrial_wall_transforms,
            industrial_wall_colors,
            streaming_chunk_config
        )

        assert(count == industrial_wall_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = industrial_wall_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                industrial_wall_transforms[i]
            )
            batch.set_instance_color(
                i,
                industrial_wall_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityIndustrialWallBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[IndustrialWall] Batched volumes: ",
        industrial_wall_transforms.size()
    )

    industrial_wall_transforms.clear()
    industrial_wall_colors.clear()


func create_industrial_gate(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    create_box(position_value, size_value, color, false)

    industrial_gate_transforms.append(
        box_transforms.pop_back()
    )

    industrial_gate_colors.append(
        box_colors.pop_back()
    )


func create_industrial_gate_batch() -> void:
    if industrial_gate_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/industrial_gate.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityIndustrialGateBatch",
            mesh,
            industrial_gate_transforms,
            industrial_gate_colors,
            streaming_chunk_config
        )

        assert(count == industrial_gate_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = industrial_gate_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                industrial_gate_transforms[i]
            )
            batch.set_instance_color(
                i,
                industrial_gate_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityIndustrialGateBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[IndustrialGate] Batched volumes: ",
        industrial_gate_transforms.size()
    )

    industrial_gate_transforms.clear()
    industrial_gate_colors.clear()


var park_path_mesh: ArrayMesh


func create_park_path(origin: Vector3) -> void:
    if park_path_mesh == null:
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)

        add_park_path_section(surface, -1.25, 1.25, -13.0, 13.0)
        add_park_path_section(surface, -13.0, -1.25, -1.25, 1.25)
        add_park_path_section(surface, 1.25, 13.0, -1.25, 1.25)

        park_path_mesh = surface.commit()
        park_path_mesh.surface_set_material(
            0,
            preload("res://assets/materials/environment/park_path.tres")
        )

    var visual := MeshInstance3D.new()
    visual.name = "ParkPath"
    visual.mesh = park_path_mesh
    visual.position = origin + Vector3(0, 0.30, 0)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)


func add_park_path_section(
    surface: SurfaceTool,
    min_x: float,
    max_x: float,
    min_z: float,
    max_z: float
) -> void:
    var vertices: Array[Vector3] = [
        Vector3(min_x, 0, min_z),
        Vector3(max_x, 0, min_z),
        Vector3(max_x, 0, max_z),
        Vector3(min_x, 0, max_z)
    ]

    for index in [0, 1, 2, 0, 2, 3]:
        var vertex := vertices[index]

        surface.set_normal(Vector3.UP)
        surface.set_uv(Vector2(vertex.x, vertex.z) / 2.0)
        surface.add_vertex(vertex)


func register_rooftop_antenna(
    center: Vector3,
    color: Color
) -> void:
    rooftop_antennas.append({
        "center": center,
        "color": color
    })


func create_building_beacons() -> void:
    rooftop_antennas.sort_custom(
        func(a: Dictionary, b: Dictionary) -> bool:
            var first: Vector3 = a["center"]
            var second: Vector3 = b["center"]
            return first.y > second.y
    )

    var antenna_transforms: Array[Transform3D] = []
    var antenna_colors: Array[Color] = []
    var beacon_transforms: Array[Transform3D] = []
    var beacon_colors: Array[Color] = []

    var beacon_rng := RandomNumberGenerator.new()
    beacon_rng.seed = city_seed + 7193

    for i in range(rooftop_antennas.size()):
        var antenna := rooftop_antennas[i]
        var center: Vector3 = antenna["center"]
        var color: Color = antenna["color"]

        if i >= MAX_BUILDING_BEACONS:
            create_box(
                center,
                Vector3(0.08, 2.0, 0.08),
                color,
                true
            )
            continue

        antenna_transforms.append(
            Transform3D(
                Basis.IDENTITY.scaled(Vector3(0.08, 2.0, 0.08)),
                center
            )
        )

        antenna_colors.append(color)

        var body := StaticBody3D.new()
        add_child(body)
        body.position = center

        var shape := BoxShape3D.new()
        shape.size = Vector3(0.08, 2.0, 0.08)

        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)

        beacon_transforms.append(
            Transform3D(
                Basis.IDENTITY.scaled(Vector3(0.25, 0.25, 0.25)),
                center + Vector3(0, 1.125, 0)
            )
        )

        beacon_colors.append(
            Color(
                beacon_rng.randf(),
                beacon_rng.randf(),
                0.0,
                1.0
            )
        )

    var antenna_mesh := BoxMesh.new()
    antenna_mesh.size = Vector3.ONE

    var antenna_material := StandardMaterial3D.new()
    antenna_material.vertex_color_use_as_albedo = true
    antenna_material.roughness = 0.85
    antenna_mesh.material = antenna_material

    var beacon_mesh := BoxMesh.new()
    beacon_mesh.size = Vector3.ONE

    var beacon_material := ShaderMaterial.new()
    beacon_material.shader = preload(
        "res://assets/shaders/environment/beacon.gdshader"
    )
    beacon_mesh.material = beacon_material

    create_beacon_batch(
        "RooftopAntennaBatch",
        antenna_mesh,
        antenna_transforms,
        antenna_colors
    )

    create_beacon_batch(
        "BuildingBeaconBatch",
        beacon_mesh,
        beacon_transforms,
        beacon_colors
    )

    print("[BuildingBeacons] Active: ", beacon_transforms.size())

    rooftop_antennas.clear()


func create_beacon_batch(
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> void:
    if transforms.is_empty():
        return

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            batch_name,
            mesh,
            transforms,
            colors,
            streaming_chunk_config
        )
        assert(count == transforms.size())
        return

    spatial_batcher.create_global_batch(
        self,
        batch_name,
        mesh,
        transforms,
        colors
    )


func create_residential_bricks_batch() -> void:
    if residential_bricks_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/residential_bricks.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityResidentialBricksBatch",
            mesh,
            residential_bricks_transforms,
            residential_bricks_colors,
            streaming_chunk_config
        )

        assert(count == residential_bricks_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = residential_bricks_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                residential_bricks_transforms[i]
            )
            batch.set_instance_color(
                i,
                residential_bricks_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityResidentialBricksBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[ResidentialBricks] Batched volumes: ",
        residential_bricks_transforms.size()
    )

    residential_bricks_transforms.clear()
    residential_bricks_colors.clear()


func create_residential_concrete_batch() -> void:
    if residential_concrete_transforms.is_empty():
        return

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = preload(
        "res://assets/materials/environment/residential_concrete.tres"
    )

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            "CityResidentialConcreteBatch",
            mesh,
            residential_concrete_transforms,
            residential_concrete_colors,
            streaming_chunk_config
        )

        assert(count == residential_concrete_transforms.size())
    else:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = mesh
        batch.instance_count = residential_concrete_transforms.size()

        for i in range(batch.instance_count):
            batch.set_instance_transform(
                i,
                residential_concrete_transforms[i]
            )
            batch.set_instance_color(
                i,
                residential_concrete_colors[i]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = "CityResidentialConcreteBatch"
        visual.multimesh = batch
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)

    print(
        "[ResidentialConcrete] Batched volumes: ",
        residential_concrete_transforms.size()
    )

    residential_concrete_transforms.clear()
    residential_concrete_colors.clear()


var residential_house_windows: Dictionary = {}
var residential_window_glass: Array[Transform3D] = []
var residential_window_houses: Array[Vector3] = [] # residential_outage_v1
var residential_window_frames: Array[Transform3D] = []
var residential_window_colors: Array[Color] = []


func add_residential_window(pos: Vector3, angle: float) -> void:
    var rotation_basis := Basis(Vector3.UP, angle)

    var frame_color := Color("#c5c8ca")

    var variation := hash(pos.snapped(Vector3(0.1, 0.1, 0.1)))
    if variation % 3 == 0:
        frame_color = Color("#454b50")

    residential_window_glass.append(
        Transform3D(
            rotation_basis,
            pos + rotation_basis * Vector3(0, 0, 0.015)
        )
    )

    for side in [-1.0, 1.0]:
        add_residential_window_part(
            pos,
            rotation_basis,
            Vector3(side * 0.52, 0, 0.04),
            Vector3(0.06, 1.4, 0.08),
            frame_color
        )

        add_residential_window_part(
            pos,
            rotation_basis,
            Vector3(0, side * 0.67, 0.04),
            Vector3(0.98, 0.06, 0.08),
            frame_color
        )

    add_residential_window_part(
        pos,
        rotation_basis,
        Vector3(0, 0, 0.05),
        Vector3(0.045, 1.28, 0.08),
        frame_color
    )

    add_residential_window_part(
        pos,
        rotation_basis,
        Vector3(0, -0.73, 0.065),
        Vector3(1.24, 0.07, 0.17),
        Color("#9c9e9b")
    )


func add_residential_window_part(
    pos: Vector3,
    rotation_basis: Basis,
    offset: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    residential_window_frames.append(
        Transform3D(
            rotation_basis * Basis.IDENTITY.scaled(size_value),
            pos + rotation_basis * offset
        )
    )
    residential_window_colors.append(color)


func create_residential_windows_batch() -> void:
    var glass_mesh := QuadMesh.new()
    glass_mesh.size = Vector2(1.04, 1.34)

    var glass_material := preload(
        "res://assets/materials/environment/residential_window_lighting.tres"
    )

    glass_mesh.material = glass_material

    var frame_mesh := BoxMesh.new()
    frame_mesh.size = Vector3.ONE

    var frame_material := StandardMaterial3D.new()
    frame_material.albedo_color = Color.WHITE
    frame_material.vertex_color_use_as_albedo = true
    frame_material.metallic = 0.25
    frame_material.roughness = 0.45
    frame_mesh.material = frame_material

    var event_points: Array[Vector3] = [
        to_local(Vector3(28.652, 0.544, 2.042)),
        to_local(Vector3(48.040, 1.443, 10.233))
    ]

    # Preserve this event only if it was already installed.
    if has_method("_spawn_residential_dialogue_audio"):
        event_points.append(to_local(Vector3(62.459, 0.843, 46.583)))

    var profile := preload(
        "res://scripts/environment/buildings/residential/residential_night_profiles.gd"
    ).build(
        residential_house_windows,
        residential_window_glass,
        event_points,
        city_seed
    )

    var lighting_colors: Array[Color] = profile["colors"]

    print(
        "[ResidentialNight] Houses: ", profile["house_count"],
        " | Selected: ", profile["active"].size(),
        " | Permanently dark: ",
        int(profile["house_count"]) - profile["active"].size()
    )

    for center in profile["protected"]:
        print("[ResidentialNight] EVENT house: ", to_global(center))

    for center in profile["future"]:
        print("[ResidentialNight] FUTURE house: ", to_global(center))

    set_meta(
        "residential_pair_count",
        preload(
            "res://scripts/environment/buildings/commercial/night_window_profiles.gd"
        ).pair_count(lighting_colors)
    )

    set_meta(
        "residential_window_positions",
        preload(
            "res://scripts/environment/buildings/commercial/night_window_profiles.gd"
        ).pair_positions(
            residential_window_glass,
            lighting_colors
        )
    )

    create_residential_window_batch(
        "ResidentialWindowGlassBatch",
        glass_mesh,
        residential_window_glass,
        lighting_colors
    )

    # Residential indirect window lighting

    var spill_material := preload(
        "res://assets/materials/environment/residential_window_spill.tres"
    )

    spill_material.set_shader_parameter(
        "lit_fraction",
        glass_material.get_shader_parameter("lit_fraction")
    )

    var spill_mesh := preload(
        "res://scripts/environment/infrastructure/window_spill_generator.gd"
    ).create_mesh(spill_material)

    var spill_transforms: Array[Transform3D] = []
    var spill_colors: Array[Color] = []

    for i in range(residential_window_glass.size()):
        # Keep every active or reserve window. Code 0 can never light.
        if roundi(lighting_colors[i].a * 255.0) == 0:
            continue

        spill_transforms.append(residential_window_glass[i])
        spill_colors.append(lighting_colors[i])

    create_residential_window_batch(
        "ResidentialWindowSpillBatch",
        spill_mesh,
        spill_transforms,
        spill_colors
    )

    var interactive_grid := get_node_or_null("InteractivePowerGrid")
    if is_instance_valid(interactive_grid):
        var outage := preload("res://scripts/environment/infrastructure/residential_power_outage.gd").new()
        outage.name = "ResidentialPowerOutage"
        add_child(outage)
        outage.configure(self, interactive_grid, residential_window_glass, residential_window_houses, lighting_colors)

    print(
        "[WindowSpill] Window instances: ", spill_transforms.size(),
        " | Removed: ", residential_window_glass.size() - spill_transforms.size()
    )

    create_residential_window_batch(
        "ResidentialWindowFrameBatch",
        frame_mesh,
        residential_window_frames,
        residential_window_colors
    )

    print(
        "[ResidentialWindows] Windows: ",
        residential_window_glass.size(),
        " | Frame components: ",
        residential_window_frames.size()
    )


func create_residential_window_batch(
    batch_name: String,
    mesh: Mesh,
    transforms: Array[Transform3D],
    colors: Array[Color]
) -> void:
    if transforms.is_empty():
        return

    if spatial_batching_enabled and streaming_chunk_config != null and streaming_chunk_config.is_valid():
        var count := spatial_batcher.create_world_batches(
            self,
            batch_name,
            mesh,
            transforms,
            colors,
            streaming_chunk_config
        )
        assert(count == transforms.size())
        return

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = not colors.is_empty()
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for i in range(transforms.size()):
        batch.set_instance_transform(i, transforms[i])

        if batch.use_colors:
            batch.set_instance_color(i, colors[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = batch_name
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    visual.set_meta("source_transforms", transforms.duplicate())
    visual.set_meta("source_colors", colors.duplicate())
    add_child(visual)


func create_northern_road(extent: float) -> void:
    var road_center := -extent - road_width * 0.5

    var start_x := -extent

    start_x = -22.0

    create_worn_road_segment(
        start_x,
        extent,
        road_center,
        true
    )

    print(
        "[Roads] Northern road created | Length: ",
        extent * 2.0,
        " | Width: ",
        road_width
    )


func create_atm(location: Vector3, angle: float) -> void:
    var atm := preload(
        "res://scripts/environment/props/atm.gd"
    ).new()

    atm.name = "CommercialATM"
    atm.position = location
    atm.rotation.y = angle

    add_child(atm)

    print("[City] Commercial ATM created at: ", location)


func is_pedestrian_street(_x: float, _z: float) -> bool:
    return false


func create_pedestrian_streets() -> void:
    # Legacy pedestrian pavement retired.
    pass


func get_render_batch_config() -> StreamingChunkConfig:
    var args := OS.get_cmdline_user_args()

    if streaming_chunk_config == null:
        return streaming_chunk_config

    if "--enable-world-streaming" in args:
        return streaming_chunk_config

    if "--use-original-render-batching" in args:
        return streaming_chunk_config

    var requested_size: float = 24.0

    if "--enable-fine-batching" in args:
        requested_size = 18.0

    for argument in args:
        if not argument.begins_with("--render-batch-size="):
            continue

        var value := argument.get_slice("=", 1)

        if not value.is_valid_float():
            continue

        var size_value := value.to_float()

        if size_value in [18.0, 24.0, 36.0, 48.0]:
            requested_size = size_value

    if requested_size == 0.0:
        print(
            "[RenderBatch] Default chunk size: ",
            streaming_chunk_config.chunk_size
        )
        return streaming_chunk_config

    var config := (
        streaming_chunk_config.duplicate()
        as StreamingChunkConfig
    )

    if config == null:
        return streaming_chunk_config

    config.chunk_size = requested_size

    if not config.is_valid():
        return streaming_chunk_config

    print(
        "[RenderBatch] Active chunk size: ",
        config.chunk_size
    )

    return config


func _spawn_marcos() -> void:
    var packed := load(
        "res://scenes/npcs/npc_marcos.tscn"
    ) as PackedScene

    if packed == null:
        push_error("[NPC] Marcos scene could not be loaded.")
        return

    var marcos := packed.instantiate() as CharacterBody3D
    marcos.name = "Marcos"

    add_child(marcos)

    marcos.global_position = Vector3(
        -40.808,
        0.200,
        -10.746
    )

    marcos.global_rotation = Vector3(
        0.0,
        deg_to_rad(90.0),
        0.0
    )

    print("[NPC] Marcos placed: ", marcos.global_position)


func create_nightclub_outdoor() -> void:
    if "--disable-nightclub-outdoor" in OS.get_cmdline_user_args():
        return

    if has_node("NightclubOutdoorLounge"):
        return

    var lounge_scene := load(
        "res://scenes/environment/nightclub/outdoor_lounge.tscn"
    ) as PackedScene

    if lounge_scene == null:
        push_warning("[Nightclub] Scene unavailable.")
        return

    var lounge := lounge_scene.instantiate() as Node3D

    if lounge == null:
        push_warning("[Nightclub] Invalid scene root.")
        return

    lounge.name = "NightclubOutdoorLounge"

    lounge.position = to_local(
        Vector3(0, 0.210, 41.9)
    )

    lounge.rotation_degrees.y = 0.0

    add_child(lounge)
    call_deferred("_spawn_andre_at_lounge", lounge)

    print(
        "[Nightclub] Outdoor lounge placed at: ",
        lounge.global_position
    )


func create_marked_construction_site() -> void:
    if has_node("ConstructionSite"):
        return

    var site := preload(
        "res://scenes/environment/construction/construction_site.tscn"
    ).instantiate() as Node3D

    site.name = "ConstructionSite"

    site.position = to_local(
        Vector3(-41.2245, 0.2, -0.77925)
    )

    site.rotation.y = -global_rotation.y

    site.set(
        "plot_size",
        Vector2(7.6, 19.2)
    )

    add_child(site)

    print("[ConstructionSite] World position: ", site.global_position)
    print("[ConstructionSite] Plot: 7.6 x 19.2 meters")


func create_advanced_construction_site() -> void:
    if has_node("AdvancedConstructionSite"):
        return

    var site := preload(
        "res://scenes/environment/construction/advanced_construction.tscn"
    ).instantiate() as Node3D

    site.name = "AdvancedConstructionSite"

    site.position = to_local(
        Vector3(-72.0, 0.2, 0.0)
    )

    site.rotation.y = -global_rotation.y

    add_child(site)

    if not bool(site.get("startup_geometry_complete")):
        await site.startup_geometry_finished

    var night_audio := preload(
        "res://scripts/environment/construction/construction_night_audio.gd"
    ).new()

    night_audio.name = "ConstructionNightAudio"
    site.add_child(night_audio)

    print("[AdvancedConstruction] Position: ", site.global_position)


func _spawn_isabela() -> void:
    if has_node("Isabela"):
        return

    var room := get_node_or_null(
        "NightclubWalkInInterior"
    ) as Node3D

    if room == null:
        push_warning("[NPC] Nightclub entrance not found")
        return

    var packed := load(
        "res://scenes/npcs/isabela.tscn"
    ) as PackedScene

    if packed == null:
        push_warning("[NPC] Isabela scene not found")
        return

    var isabela := packed.instantiate() as Node3D

    if isabela == null:
        return

    var room_depth := float(room.get("room_depth"))

    var front_z := -(room_depth * 0.5 + 0.24)

    var queue_position := Vector3(
        1.85,
        0.0,
        front_z - 1.20
    )

    isabela.name = "Isabela"
    isabela.position = to_local(Vector3(0.676, 0.200, 44.140))

    var entrance_world := room.to_global(
        Vector3(0.0, 0.0, front_z)
    )

    var entrance_local := to_local(entrance_world)
    entrance_local = to_local(Vector3(1.363635, 0.200, 43.458707))
    var direction := entrance_local - isabela.position

    isabela.rotation.y = atan2(
        direction.x,
        direction.z
    )

    add_child(isabela)

    print("[NPC] Isabela placed: ", isabela.global_position)


func _spawn_lucas() -> void:
    if has_node("Lucas"):
        return

    var seat := get_node_or_null(
        "NightclubOutdoorLounge/LucasSeat"
    ) as Marker3D

    if seat == null:
        push_warning("[Lucas] Seat marker not found")
        return

    var packed := load(
        "res://scenes/npcs/lucas.tscn"
    ) as PackedScene

    if packed == null:
        push_warning("[Lucas] Scene unavailable")
        return

    var npc := packed.instantiate() as Node3D

    if npc == null:
        return

    npc.name = "Lucas"

    npc.transform = global_transform.affine_inverse() * seat.global_transform

    add_child(npc)

    print("[Lucas] Seated at: ", npc.global_position)




func _spawn_residential_tv_audio() -> void:
    if has_node("House01TVAudio"):
        return

    var player = preload(
        "res://scripts/environment/residential_tv_audio.gd"
    ).new()

    player.name = "House01TVAudio"

    player.position = to_local(
        Vector3(28.652, 0.544, 2.042)
    )

    add_child(player)

    print("[HouseTV] Positioned: ", player.global_position)


func _spawn_residential_shower_audio() -> void:
    if has_node("House02ShowerAudio"):
        return

    var player = preload(
        "res://scripts/environment/residential_shower_audio.gd"
    ).new()

    player.name = "House02ShowerAudio"

    player.position = to_local(
        Vector3(48.040, 1.443, 10.233)
    )

    add_child(player)

    print("[HouseShower] Positioned: ", player.global_position)


func _spawn_ambulance_ambience() -> void:
    if has_node("AmbulanceAmbience"):
        return

    var ambulance = preload(
        "res://scripts/environment/ambulance_ambience.gd"
    ).new()

    ambulance.name = "AmbulanceAmbience"

    add_child(ambulance)


func _spawn_nightclub_music() -> void:
    var room := get_node_or_null("NightclubWalkInInterior")

    if room == null:
        push_warning("[NightclubMusic] Interior not found")
        return

    if room.has_node("NightclubMusic"):
        return

    var music := preload(
        "res://scripts/environment/nightclub/nightclub_music.gd"
    ).new()

    music.name = "NightclubMusic"
    room.add_child(music)

    print("[NightclubMusic] Music integrated")



func _spawn_industrial_pump_audio() -> void:
    if has_node("IndustrialPumpAudio"):
        return

    var controller := Node3D.new()
    controller.name = "IndustrialPumpAudio"

    controller.set_script(
        preload("res://scripts/environment/industrial_pump_audio.gd")
    )

    add_child(controller)





func report_startup_progress(value: float) -> void:
    if not startup_checkpoints_enabled:
        return
    var startup := get_node_or_null("/root/StartupController")
    if startup != null:
        startup.call("report_city_progress", value)


func wait_for_startup_generation() -> void:
    if not startup_generation_complete:
        await startup_generation_finished


func startup_render_checkpoint(force: bool = false) -> void:
    if not startup_checkpoints_enabled:
        return

    var elapsed := Time.get_ticks_usec() - startup_checkpoint_usec
    if not force and elapsed < STARTUP_FRAME_BUDGET_USEC:
        return

    # Yield to a real frame, rather than attempting a forced draw
    # while the SceneTree is still processing a synchronous callback.
    await get_tree().process_frame
    startup_checkpoint_usec = Time.get_ticks_usec()

func _spawn_andre_at_lounge(lounge: Node3D) -> void:
    if not is_instance_valid(lounge):
        return
    var andre_spawner = load("res://scripts/npcs/andre_spawn.gd")
    if andre_spawner != null:
        andre_spawner.spawn(lounge)
        var vinicius_spawner = load("res://scripts/npcs/vinicius_spawn.gd")
        vinicius_spawner.spawn(lounge)
        var isabela_dancer_spawner = load("res://scripts/npcs/isabela_dancer_spawn.gd")
        isabela_dancer_spawner.spawn(lounge)


func is_cleared_northern_plot(origin: Vector3) -> bool:
    if (
        "--enable-laboratory" in OS.get_cmdline_user_args()
        and origin.distance_to(LaboratoryLayout.POSITION) < 0.1
    ):
        return false

    return (
        origin.is_equal_approx(Vector3(-72.0, 0.0, -72.0))
        or origin.is_equal_approx(Vector3(-36.0, 0.0, -72.0))
    )


func is_northern_cleanup_point(point: Vector3) -> bool:
    if "--enable-laboratory" in OS.get_cmdline_user_args():
        return false

    return Rect2(
        -86.0, -94.0, 64.0, 36.0
    ).has_point(Vector2(point.x, point.z))


func is_cleared_southern_plot(origin: Vector3) -> bool:
    if not is_equal_approx(origin.z, 72.0):
        return false

    for x in [-72.0, -36.0, 0.0, 36.0, 72.0]:
        if is_equal_approx(origin.x, x):
            return true

    return false


func is_southern_cleanup_point(point: Vector3) -> bool:
    var position := Vector2(point.x, point.z)

    if position.distance_to(Vector2(-54.0, 54.0)) <= 10.0:
        return false

    return Rect2(
        -86.0, 58.0, 172.0, 29.0
    ).has_point(position)


func is_urban_cleanup_point(point: Vector3) -> bool:
    return (
        is_northern_cleanup_point(point)
        or is_southern_cleanup_point(point)
    )
