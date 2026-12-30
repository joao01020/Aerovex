extends Node

const WARMUP_DURATION: float = 3.0
const SAMPLE_DURATION: float = 10.0

const SCENARIOS: Array[Dictionary] = [
    {
        "name": "Residence",
        "position": Vector3(29.5, 1.7, -4.0),
        "direction": Vector3(0, 0, -1)
    },
    {
        "name": "Commercial district",
        "position": Vector3(-54, 3, 18),
        "direction": Vector3(0, 0, -1)
    },
    {
        "name": "Industrial district",
        "position": Vector3(54, 5, -45),
        "direction": Vector3(0, -0.1, -1)
    },
    {
        "name": "Railway",
        "position": Vector3(-270, 8, 0),
        "direction": Vector3(-0.5, -0.15, -1)
    },
    {
        "name": "City overview",
        "position": Vector3(0, 65, 110),
        "direction": Vector3(0, -0.45, -1)
    },
    {
        "name": "City rotation",
        "position": Vector3(0, 25, 0),
        "direction": Vector3(0, -0.15, -1),
        "rotate": true
    }
]

var camera: Camera3D
var frame_times: Array[float] = []
var draw_calls: Array[float] = []
var primitives: Array[float] = []
var rendered_objects: Array[float] = []
var results: Array[Dictionary] = []


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS


func run(world: Node3D) -> void:

    if "--benchmark-city-audit" in OS.get_cmdline_user_args():
        audit_city_meshes(world)
        get_tree().quit()
        return

    var atmosphere := world.get_node_or_null("Atmosphere")

    if atmosphere == null:
        push_error("[AutoBenchmark] Atmosphere not found")
        get_tree().quit(1)
        return

    var night_test := "--benchmark-night" in OS.get_cmdline_user_args()
    var benchmark_hour: float = 0.0 if night_test else 12.0

    atmosphere.set("current_hour", benchmark_hour)
    atmosphere.set("time_paused", true)
    atmosphere.call("update_atmosphere")

    if night_test:
        var streetlights := world.get_node_or_null("Streetlights")

        if streetlights == null or not streetlights.has_method("update_lighting"):
            push_error("[AutoBenchmark] Streetlight update unavailable")
            get_tree().quit(1)
            return

        streetlights.call("update_lighting", 0.0)

    get_tree().paused = true

    if "--enable-occlusion-culling" in OS.get_cmdline_user_args():
        world.get_viewport().use_occlusion_culling = true

        print(
            "[Occlusion] Enabled | Occluders: ",
            world.find_children(
                "*", "OccluderInstance3D", true, false
            ).size()
        )

    camera = Camera3D.new()
    camera.name = "BenchmarkCamera"
    camera.fov = 90.0
    camera.near = 0.1
    camera.far = 600.0

    world.add_child(camera)
    camera.make_current()

    print("[AutoBenchmark] Starting")
    print("[AutoBenchmark] Resolution: ",
        world.get_viewport().get_visible_rect().size)
    print("[AutoBenchmark] Hour: ", "%02d:00" % int(benchmark_hour))
    print("[AutoBenchmark] VSync: ",
        DisplayServer.window_get_vsync_mode())
    print("[AutoBenchmark] Max FPS: ", Engine.max_fps)

    if "--benchmark-occlusion" in OS.get_cmdline_user_args():
        await run_occlusion_comparison(world)
    elif "--benchmark-urban-terrain" in OS.get_cmdline_user_args():
        await run_scenario(SCENARIOS[4])
        await run_scenario({
            "name": "High altitude",
            "position": Vector3(0, 220, 70),
            "direction": Vector3(0, -1, -0.32)
        })
    elif "--benchmark-foliage" in OS.get_cmdline_user_args():
        await run_foliage_isolation(world)
    elif "--benchmark-vegetation" in OS.get_cmdline_user_args():
        await run_vegetation_isolation(world)
    elif "--benchmark-plaza" in OS.get_cmdline_user_args():
        await run_plaza_isolation(world)
    elif "--benchmark-lights" in OS.get_cmdline_user_args():
        await run_light_isolation(world)
    elif "--benchmark-detailed" in OS.get_cmdline_user_args():
        await run_detailed_isolation(world)
    elif "--benchmark-isolation" in OS.get_cmdline_user_args():
        await run_isolation(world)
    else:
        for scenario in SCENARIOS:
            await run_scenario(scenario)

    print("[AutoBenchmark] Summary")

    for result in results:
        print("[AutoBenchmark] ", JSON.stringify(result))

    print("[AutoBenchmark] Completed: ",
        results.size(), "/", expected_scenarios())

    get_tree().quit(0 if results.size() == expected_scenarios() else 1)


func run_scenario(scenario: Dictionary) -> void:
    frame_times.clear()
    draw_calls.clear()
    primitives.clear()
    rendered_objects.clear()

    camera.global_position = scenario["position"]

    var direction: Vector3 = scenario["direction"]

    camera.look_at(
        camera.global_position + direction,
        Vector3.UP
    )

    camera.reset_physics_interpolation()

    print("[AutoBenchmark] Scenario: ", scenario["name"])

    var lighting_test := (
        "--benchmark-lights" in OS.get_cmdline_user_args()
        or "--benchmark-plaza" in OS.get_cmdline_user_args()
        or "--benchmark-vegetation" in OS.get_cmdline_user_args()
        or "--benchmark-foliage" in OS.get_cmdline_user_args()
    )
    var warmup_duration: float = 15.0 if lighting_test else WARMUP_DURATION
    var sample_duration: float = 20.0 if lighting_test else SAMPLE_DURATION

    var warmup_start := Time.get_ticks_usec()

    while elapsed_since(warmup_start) < warmup_duration:
        await RenderingServer.frame_post_draw

    var started := Time.get_ticks_usec()
    var previous := started

    while elapsed_since(started) < sample_duration:
        if scenario.get("rotate", false):
            var progress := clampf(
                elapsed_since(started) / sample_duration,
                0.0,
                1.0
            )

            var angle := progress * TAU

            var heading := Vector3(
                sin(angle),
                -0.15,
                -cos(angle)
            )

            camera.look_at(
                camera.global_position + heading,
                Vector3.UP
            )

            camera.reset_physics_interpolation()

        await RenderingServer.frame_post_draw

        var now := Time.get_ticks_usec()
        var frame_ms := float(now - previous) / 1000.0
        previous = now

        if frame_ms <= 0.0:
            continue

        frame_times.append(frame_ms)

        draw_calls.append(
            Performance.get_monitor(
                Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME
            )
        )

        primitives.append(
            Performance.get_monitor(
                Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME
            )
        )

        rendered_objects.append(
            Performance.get_monitor(
                Performance.RENDER_TOTAL_OBJECTS_IN_FRAME
            )
        )

    report(scenario["name"])
    report_memory(scenario["name"])


func report_memory(scenario_name: String) -> void:
    var mib: float = 1048576.0

    var metrics := {
        "scenario": scenario_name,
        "video_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.RENDER_VIDEO_MEM_USED
            ) / mib, 0.01
        ),
        "texture_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.RENDER_TEXTURE_MEM_USED
            ) / mib, 0.01
        ),
        "buffer_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.RENDER_BUFFER_MEM_USED
            ) / mib, 0.01
        ),
        "static_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.MEMORY_STATIC
            ) / mib, 0.01
        )
    }

    print("[MemoryBenchmark] ", JSON.stringify(metrics))


func elapsed_since(started: int) -> float:
    return float(
        Time.get_ticks_usec() - started
    ) / 1000000.0


func average(values: Array[float]) -> float:
    if values.is_empty():
        return 0.0

    var total: float = 0.0

    for value in values:
        total += value

    return total / values.size()


func percentile(
    sorted: Array[float],
    fraction: float
) -> float:
    var index := clampi(
        ceili(sorted.size() * fraction) - 1,
        0,
        sorted.size() - 1
    )

    return sorted[index]


func report(scenario_name: String) -> void:
    if frame_times.is_empty():
        push_error("[AutoBenchmark] No frame samples")
        get_tree().quit(1)
        return

    var sorted := frame_times.duplicate()
    sorted.sort()

    var avg_frame := average(sorted)

    var slow_count := maxi(
        1,
        ceili(sorted.size() * 0.01)
    )

    var slow_total: float = 0.0

    for index in range(
        sorted.size() - slow_count,
        sorted.size()
    ):
        slow_total += sorted[index]

    var result := {
        "scenario": scenario_name,
        "frames": sorted.size(),
        "fps_avg": snappedf(1000.0 / avg_frame, 0.01),
        "fps_min": snappedf(1000.0 / sorted.back(), 0.01),
        "fps_max": snappedf(1000.0 / sorted.front(), 0.01),
        "fps_1_percent_low": snappedf(
            1000.0 / (slow_total / slow_count),
            0.01
        ),
        "frame_ms": snappedf(avg_frame, 0.01),
        "p95_ms": snappedf(percentile(sorted, 0.95), 0.01),
        "p99_ms": snappedf(percentile(sorted, 0.99), 0.01),
        "draw_calls": roundi(average(draw_calls)),
        "primitives": roundi(average(primitives)),
        "rendered_objects": roundi(average(rendered_objects))
    }

    results.append(result)

    print("[AutoBenchmark] Result: ", JSON.stringify(result))


func expected_scenarios() -> int:

    if "--benchmark-occlusion" in OS.get_cmdline_user_args():
        return 6


    if "--benchmark-urban-terrain" in OS.get_cmdline_user_args():
        return 2

    if "--benchmark-foliage" in OS.get_cmdline_user_args():
        return 5

    if "--benchmark-vegetation" in OS.get_cmdline_user_args():
        return 6

    if "--benchmark-plaza" in OS.get_cmdline_user_args():
        return 6

    if "--benchmark-lights" in OS.get_cmdline_user_args():
        return 5

    if "--benchmark-detailed" in OS.get_cmdline_user_args():
        return 12

    if "--benchmark-isolation" in OS.get_cmdline_user_args():
        return 8

    return SCENARIOS.size()


func run_isolation(world: Node3D) -> void:
    var scenario: Dictionary = SCENARIOS[4].duplicate()

    scenario["name"] = "Isolation baseline"
    await run_scenario(scenario)

    var groups: Dictionary = {
        "City": ["City"],
        "Terrain": ["Terrain"],
        "Vegetation": ["City/Vegetation"],
        "Vehicles and wildlife": [
            "City/Vehicles",
            "City/Wildlife"
        ],
        "Railway": ["Railway"],
        "Infrastructure": [
            "CommunicationTower",
            "Streetlights",
            "SurveillanceGenerator",
            "AdvertisingBillboard",
            "PublicClock",
            "SubwayStation"
        ],
        "Clouds": ["Atmosphere"]
    }

    for group_name in groups:
        var targets: Array[Node3D] = []
        var previous_visibility: Array[bool] = []

        for path in groups[group_name]:
            var root := world.get_node_or_null(path)

            if root == null:
                continue

            if group_name == "Clouds":
                for child in root.get_children():
                    if child is Node3D:
                        targets.append(child)
            elif root is Node3D:
                targets.append(root)

        for target in targets:
            previous_visibility.append(target.visible)
            target.hide()

        print(
            "[Isolation] Hidden group: ", group_name,
            " | Targets: ", targets.size()
        )

        scenario["name"] = "Without " + group_name
        await run_scenario(scenario)

        for index in range(targets.size()):
            targets[index].visible = previous_visibility[index]


func run_detailed_isolation(world: Node3D) -> void:
    var scenario: Dictionary = SCENARIOS[4].duplicate()
    var city := world.get_node("City")

    scenario["name"] = "Detailed baseline"
    await run_scenario(scenario)

    var groups: Dictionary = {
        "City geometry": [],
        "Reflective glass": [],
        "Building materials": [],
        "Traffic lights": ["City/TrafficLights"],
        "Traffic signs": ["City/TrafficSigns"],
        "Communication tower": ["CommunicationTower"],
        "Streetlights": ["Streetlights"],
        "Surveillance": ["SurveillanceGenerator"],
        "Billboard": ["AdvertisingBillboard"],
        "Public clock": ["PublicClock"],
        "Subway": ["SubwayStation"]
    }

    var material_prefixes := [
        "CityBuildingConcreteBatch",
        "CityRoofTilesBatch",
        "CityResidentialBricksBatch",
        "CityResidentialConcreteBatch",
        "CityFacadePanelsBatch",
        "CityIndustrialWallBatch",
        "CityIndustrialGateBatch"
    ]

    for node in city.get_children():
        if not node is MultiMeshInstance3D:
            continue

        var node_name := String(node.name)
        var node_path := String(world.get_path_to(node))

        if node_name.begins_with("CityGeometryBatch"):
            groups["City geometry"].append(node_path)
        elif node_name.begins_with("ReflectiveGlassBatch"):
            groups["Reflective glass"].append(node_path)
        else:
            for prefix in material_prefixes:
                if node_name.begins_with(prefix):
                    groups["Building materials"].append(node_path)
                    break

    for group_name in groups:
        var targets: Array[Node3D] = []
        var previous_visibility: Array[bool] = []

        for node_path in groups[group_name]:
            var target := world.get_node_or_null(node_path) as Node3D

            if target == null:
                continue

            targets.append(target)
            previous_visibility.append(target.visible)
            target.hide()

        print(
            "[DetailedIsolation] ", group_name,
            " | Targets: ", targets.size()
        )

        scenario["name"] = "Without " + group_name
        await run_scenario(scenario)

        for index in range(targets.size()):
            targets[index].visible = previous_visibility[index]


func run_light_isolation(world: Node3D) -> void:
    var groups: Array[String] = [
        "OmniLight3D",
        "SpotLight3D",
        "DirectionalLight3D"
    ]

    var scenario: Dictionary = SCENARIOS[4].duplicate()

    for light_type in groups:
        var nodes := world.find_children(
            "*", light_type, true, false
        )

        var active_count: int = 0

        for node in nodes:
            var light := node as Light3D

            if light.is_visible_in_tree() and light.light_energy > 0.0:
                active_count += 1

        print(
            "[LightAudit] ", light_type,
            " | Total: ", nodes.size(),
            " | Active: ", active_count
        )

    scenario["name"] = "Lighting baseline"
    await run_scenario(scenario)

    for light_type in groups:
        var nodes := world.find_children(
            "*", light_type, true, false
        )

        var previous_visibility: Dictionary = {}

        for node in nodes:
            var light := node as Light3D
            previous_visibility[light] = light.visible
            light.visible = false

        scenario["name"] = "Without " + light_type
        await run_scenario(scenario)

        var remaining_active: int = 0

        for node in nodes:
            var light := node as Light3D

            if light.is_visible_in_tree() and light.light_energy > 0.0:
                remaining_active += 1

        print(
            "[LightAudit] Isolation check: ", light_type,
            " | Remaining active: ", remaining_active
        )

        if remaining_active > 0:
            push_error("[LightAudit] Light isolation failed")

        for light in previous_visibility:
            light.visible = previous_visibility[light]

    scenario["name"] = "Lighting baseline repeat"
    await run_scenario(scenario)


func run_plaza_isolation(world: Node3D) -> void:
    var plaza := world.find_child("CentralPlaza", true, false)

    if plaza == null:
        push_error("[PlazaBenchmark] CentralPlaza not found")
        return

    var original := preload(
        "res://assets/materials/environment/plaza_worn.tres"
    )

    var optimized := preload(
        "res://assets/materials/environment/plaza_optimized.tres"
    )

    var surfaces: Array[MeshInstance3D] = []

    for node in plaza.find_children(
        "*", "MeshInstance3D", true, false
    ):
        var visual := node as MeshInstance3D

        if visual.mesh == null:
            continue

        if visual.mesh.get_surface_count() == 0:
            continue

        var material := visual.get_active_material(0)

        if material == original or material == optimized:
            surfaces.append(visual)

    if surfaces.is_empty():
        push_error("[PlazaBenchmark] No pavement surfaces found")
        return

    print("[PlazaBenchmark] Pavement surfaces: ", surfaces.size())

    var scenario := {
        "name": "Plaza original",
        "position": Vector3(6.6, 9.3, -5.2),
        "direction": Vector3(-0.65, -0.35, 0.52)
    }

    for visual in surfaces:
        visual.material_override = original

    await run_scenario(scenario)

    for visual in surfaces:
        visual.material_override = optimized

    scenario["name"] = "Plaza optimized"
    await run_scenario(scenario)

    for visual in surfaces:
        visual.hide()

    scenario["name"] = "Plaza without pavement"
    await run_scenario(scenario)

    for visual in surfaces:
        visual.material_override = original
        visual.show()

    scenario["name"] = "Plaza original repeat"
    await run_scenario(scenario)

    var subway: Node3D = null

    for node in world.find_children("*", "Node3D", true, false):
        if node.has_method("set_interiors_visible"):
            subway = node
            break

    if subway == null:
        push_error("[PlazaBenchmark] Subway not found")
        return

    var previous_processing := subway.is_processing()
    var previous_visibility: bool = subway.get("interiors_visible")

    subway.set_process(false)
    subway.call("set_interiors_visible", false)

    scenario["name"] = "Plaza without subway interiors"
    await run_scenario(scenario)

    subway.call("set_interiors_visible", previous_visibility)
    subway.set_process(previous_processing)

    scenario["name"] = "Plaza subway restored"
    await run_scenario(scenario)



func run_vegetation_isolation(world: Node3D) -> void:
    var vegetation := world.find_child("Vegetation", true, false)

    if vegetation == null:
        push_error("[VegetationBenchmark] Vegetation not found")
        return

    var manager := vegetation.get_node_or_null("LodManager")

    if manager == null:
        push_error("[VegetationBenchmark] LOD manager not found")
        return

    var visuals: Array[Node3D] = []

    for tree in vegetation.get_children():
        var visual := tree.get_node_or_null("Visual") as Node3D

        if visual != null and visual.has_method("set_level"):
            visuals.append(visual)

    if visuals.is_empty():
        push_error("[VegetationBenchmark] No tree visuals found")
        return

    print("[VegetationBenchmark] Trees: ", visuals.size())

    var scenario := {
        "name": "Vegetation baseline",
        "position": Vector3(6.6, 9.3, -5.2),
        "direction": Vector3(-0.65, -0.35, 0.52)
    }

    var position: Vector3 = scenario["position"]

    manager.call("update_instances", position)

    var original_levels: Array[int] = []

    for visual in visuals:
        original_levels.append(int(visual.get("current_level")))

    print(
        "[VegetationBenchmark] Baseline distribution: ",
        manager.call("get_distribution")
    )

    await run_scenario(scenario)

    for level in range(3):
        for visual in visuals:
            visual.call("set_level", level)

        scenario["name"] = "Vegetation LOD %d" % level

        print(
            "[VegetationBenchmark] Distribution: ",
            manager.call("get_distribution")
        )

        await run_scenario(scenario)

    for visual in visuals:
        visual.hide()

    scenario["name"] = "Vegetation hidden"
    await run_scenario(scenario)

    for index in range(visuals.size()):
        visuals[index].call("set_level", original_levels[index])
        visuals[index].show()

    scenario["name"] = "Vegetation restored"

    print(
        "[VegetationBenchmark] Restored distribution: ",
        manager.call("get_distribution")
    )

    await run_scenario(scenario)


func run_foliage_isolation(world: Node3D) -> void:
    var vegetation := world.find_child(
        "Vegetation", true, false
    )

    if vegetation == null:
        push_error("[FoliageBenchmark] Vegetation not found")
        return

    var manager := vegetation.get_node_or_null("LodManager")

    if manager == null:
        push_error("[FoliageBenchmark] LOD manager not found")
        return

    var scenario := {
        "name": "Foliage depth pre-pass",
        "position": Vector3(6.6, 9.3, -5.2),
        "direction": Vector3(-0.65, -0.35, 0.52)
    }

    manager.call("update_instances", scenario["position"])

    var surfaces: Array[Dictionary] = []

    for node in vegetation.find_children(
        "*", "MeshInstance3D", true, false
    ):
        var visual := node as MeshInstance3D

        if visual.mesh == null:
            continue

        for index in range(visual.mesh.get_surface_count()):
            var material := (
                visual.get_active_material(index)
                as BaseMaterial3D
            )

            if material == null:
                continue

            if material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
                continue

            var material_name := material.resource_name.to_lower()
            var texture_path := ""

            if material.albedo_texture != null:
                texture_path = material.albedo_texture.resource_path.to_lower()

            if "leaves" not in material_name and "leaves" not in texture_path:
                continue

            surfaces.append({
                "visual": visual,
                "index": index,
                "material": material,
                "override": visual.get_surface_override_material(index)
            })

    if surfaces.is_empty():
        push_error("[FoliageBenchmark] No leaf surfaces found")
        return

    print("[FoliageBenchmark] Leaf surfaces: ", surfaces.size())
    print(
        "[FoliageBenchmark] LOD distribution: ",
        manager.call("get_distribution")
    )

    await run_scenario(scenario)

    for threshold in [0.3, 0.5, 0.7]:
        var cache: Dictionary = {}

        for entry in surfaces:
            var original: BaseMaterial3D = entry["material"]
            var key := original.get_instance_id()

            if not cache.has(key):
                var optimized := original.duplicate() as BaseMaterial3D

                optimized.transparency = (
                    BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
                )

                optimized.alpha_scissor_threshold = threshold
                cache[key] = optimized

            var visual: MeshInstance3D = entry["visual"]

            visual.set_surface_override_material(
                entry["index"], cache[key]
            )

        scenario["name"] = "Foliage alpha scissor %.1f" % threshold
        await run_scenario(scenario)

    for entry in surfaces:
        var visual: MeshInstance3D = entry["visual"]

        visual.set_surface_override_material(
            entry["index"], entry["override"]
        )

    scenario["name"] = "Foliage depth pre-pass restored"
    await run_scenario(scenario)


func run_occlusion_comparison(world: Node3D) -> void:

    var viewport := world.get_viewport()
    var original := viewport.use_occlusion_culling

    for index in [1, 4]:
        var scenario := SCENARIOS[index].duplicate()
        var base_name: String = scenario["name"]

        viewport.use_occlusion_culling = false

        scenario["name"] = base_name + " | Occlusion OFF"
        await run_scenario(scenario)

        viewport.use_occlusion_culling = true

        scenario["name"] = base_name + " | Occlusion ON"
        await run_scenario(scenario)

        viewport.use_occlusion_culling = false

        scenario["name"] = base_name + " | OFF repeat"
        await run_scenario(scenario)

    viewport.use_occlusion_culling = original


func audit_city_meshes(world: Node3D) -> void:

    var branches: Dictionary = {}
    var materials: Dictionary = {}

    var total_meshes := 0
    var total_surfaces := 0

    for node in world.find_children(
        "*", "MeshInstance3D", true, false
    ):
        var visual := node as MeshInstance3D

        if visual.mesh == null:
            continue

        if not visual.is_visible_in_tree():
            continue

        var branch: Node = visual

        while branch.get_parent() != world:
            if branch.get_parent() == null:
                break

            branch = branch.get_parent()

        var category := String(branch.name)

        if category == "City":
            var child: Node = visual

            while child.get_parent() != branch:
                if child.get_parent() == null:
                    break

                child = child.get_parent()

            var child_name := String(child.name)

            if child_name.begins_with("@"):
                child_name = child.get_class()

            category += "/" + child_name

        var count := visual.mesh.get_surface_count()

        total_meshes += 1
        total_surfaces += count

        branches[category] = int(
            branches.get(category, 0)
        ) + count

        for i in range(count):
            var material := visual.get_active_material(i)
            var key := "Default material"

            if material != null:
                key = material.resource_path

                if key.is_empty():
                    key = "%s:%s:%d" % [
                        material.get_class(),
                        material.resource_name,
                        material.get_instance_id()
                    ]

            materials[key] = int(
                materials.get(key, 0)
            ) + 1

    print("[MeshAudit] Individual meshes: ", total_meshes)
    print("[MeshAudit] Mesh surfaces: ", total_surfaces)

    print_audit_ranking("BRANCH", branches)
    print_audit_ranking("MATERIAL", materials)


func print_audit_ranking(
    category: String,
    values: Dictionary
) -> void:

    var keys := values.keys()

    keys.sort_custom(
        func(a, b):
            return int(values[a]) > int(values[b])
    )

    for i in range(mini(keys.size(), 25)):
        var key = keys[i]

        print(
            "[MeshAudit] ",
            category,
            " | ",
            key,
            " | Surfaces: ",
            values[key]
        )
