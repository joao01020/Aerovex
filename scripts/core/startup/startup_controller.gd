extends Node

const LoadingScreen = preload(
    "res://scripts/core/startup/loading_screen.gd"
)

const RenderWarmup = preload(
    "res://scripts/core/startup/render_warmup.gd"
)

const WORLD_PATH: String = "res://scenes/world/main.tscn"

var loading_screen: CanvasLayer
var is_loading: bool = true
var startup_last_frame_usec: int = 0
var startup_resources: Array[Resource] = []
var startup_viewport: Viewport
var startup_previous_disable_3d := false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process("--profile-startup-frames" in OS.get_cmdline_user_args())
    call_deferred("_open_main_menu")


func _process(_delta: float) -> void:
    if not is_loading:
        set_process(false)
        return
    var now := Time.get_ticks_usec()
    if startup_last_frame_usec > 0:
        var gap := now - startup_last_frame_usec
        if gap >= 100000:
            var phase := "Preparando o mundo"
            if is_instance_valid(loading_screen):
                phase = str(loading_screen.get("status_label").text)
            print("[StartupFrame] ", gap / 1000.0, " ms | ", phase)
    startup_last_frame_usec = now


func start_game() -> void:
    var scene := get_tree().current_scene

    if scene == null or scene.scene_file_path != "res://scenes/core/bootstrap.tscn":
        is_loading = false
        return

    var started := Time.get_ticks_msec()

    var headless := DisplayServer.get_name() == "headless"

    var skip_warmup := (
        headless
        or "--skip-render-warmup" in OS.get_cmdline_user_args()
    )

    if not headless:
        loading_screen = LoadingScreen.new()
        add_child(loading_screen)

        await RenderingServer.frame_post_draw

    get_tree().paused = true

    var result: Error

    var benchmark_mode := (
        "--benchmark-auto" in OS.get_cmdline_user_args()
    )

    if headless or benchmark_mode:
        result = get_tree().change_scene_to_file(WORLD_PATH)

    else:
        loading_screen.update_progress(
            0.0,
            "Preparando o mundo..."
        )

        var request := ResourceLoader.load_threaded_request(
            WORLD_PATH,
            "PackedScene",
            false
        )

        if request != OK:
            push_error("[Startup] World loading request failed")
            get_tree().quit(1)
            return

        var last_progress := -1.0

        while true:
            var progress: Array = []

            var status := ResourceLoader.load_threaded_get_status(
                WORLD_PATH,
                progress
            )

            if status == ResourceLoader.THREAD_LOAD_LOADED:
                var packed := ResourceLoader.load_threaded_get(
                    WORLD_PATH
                ) as PackedScene

                if packed == null:
                    push_error("[Startup] Invalid loaded world")
                    get_tree().quit(1)
                    return

                if use_incremental_startup():
                    await _prefetch_startup_resources()
                    _suspend_world_rendering()

                loading_screen.update_progress(
                    30.0,
                    "Preparando o mundo..."
                )

                await loading_screen.wait_for_visual_progress(
                    30.0,
                    1200
                )

                result = get_tree().change_scene_to_packed(
                    packed
                )

                break

            if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
                push_error("[Startup] Threaded loading failed")
                get_tree().quit(1)
                return

            if not progress.is_empty():
                var value := clampf(
                    float(progress[0]),
                    0.0,
                    1.0
                ) * 30.0

                if value - last_progress >= 0.25:
                    last_progress = value

                    loading_screen.update_progress(
                        value,
                        "Preparando o mundo..."
                    )

            await get_tree().process_frame

    if result != OK:
        push_error("[Startup] Failed to load world")
        get_tree().quit(1)
        return

    await get_tree().scene_changed

    var world := get_tree().current_scene as Node3D

    if world == null:
        push_error("[Startup] Invalid world scene")
        get_tree().quit(1)
        return

    var city := world.get_node_or_null("City")
    if city != null:
        await city.call("wait_for_startup_generation")

    if city != null and bool(city.get("startup_checkpoints_enabled")):
        await get_tree().process_frame

    var mission_hud := world.get_node_or_null("MissionHUD")
    if mission_hud != null and not bool(mission_hud.get("startup_navigation_complete")):
        await mission_hud.startup_navigation_finished

    var station := world.get_node_or_null("SubwayStation")
    if station != null and not bool(station.get("startup_station_complete")):
        await station.startup_station_finished

    var residence := world.get_node_or_null("PlayerResidence")
    if residence != null and not bool(residence.get("startup_residence_complete")):
        await residence.startup_residence_finished

    var railway := world.get_node_or_null("Railway")
    if railway != null and not bool(railway.get("startup_railway_complete")):
        await railway.startup_railway_finished

    if city != null and bool(city.get("startup_checkpoints_enabled")):
        await get_tree().process_frame

    print(
        "[Startup] World initialized in ",
        Time.get_ticks_msec() - started,
        " ms"
    )

    if "--audit-rendering" in OS.get_cmdline_user_args():
        var audit = preload(
            "res://scripts/debug/rendering_audit.gd"
        )
        audit.run(world)

    # The first full frame after re-enabling 3D was the largest stall.
    # Keep the active gameplay camera empty until the warmup camera takes over.
    var isolated_camera: Camera3D
    var isolated_mask: int = -1
    if (
        use_incremental_startup()
        and not skip_warmup
        and "--disable-staged-render-warmup" not in OS.get_cmdline_user_args()
    ):
        isolated_camera = world.get_viewport().get_camera_3d()
        if is_instance_valid(isolated_camera):
            isolated_mask = isolated_camera.cull_mask
            isolated_camera.cull_mask = 0
            print("[StartupRender] Gameplay camera isolated for graphical prewarm")

    _resume_world_rendering()
    startup_resources.clear()

    if not headless and "--disable-advanced-hlod-prewarm" not in OS.get_cmdline_user_args():
        var advanced_site := world.get_node_or_null(
            "City/AdvancedConstructionSite"
        )

        if advanced_site != null:
            loading_screen.update_progress(
                45.0,
                "Preparando estruturas gráficas..."
            )

            advanced_site.connect(
                "prewarm_progress_changed",
                func(value: float) -> void:
                    loading_screen.update_progress(
                        45.0 + value * 10.0,
                        "Preparando estruturas gráficas..."
                    )
            )
            await advanced_site.call(
                "prewarm_advanced_geometry"
            )

    if not skip_warmup:
        loading_screen.update_progress(
            55.0,
            "Preparando recursos gráficos..."
        )

        var warmup := RenderWarmup.new()
        add_child(warmup)

        warmup.progress_changed.connect(
            func(value: float) -> void:
                loading_screen.update_progress(
                    55.0 + value * 40.0,
                    "Preparando recursos gráficos..."
                )
        )

        await warmup.prepare(world, isolated_mask)
        if is_instance_valid(isolated_camera) and isolated_mask >= 0:
            isolated_camera.cull_mask = isolated_mask
        warmup.queue_free()

    if is_instance_valid(loading_screen):
        var cinematic := (
            "--benchmark-auto" not in OS.get_cmdline_user_args()
        )

        await loading_screen.finish_loading(cinematic)

        loading_screen.queue_free()
        loading_screen = null

    is_loading = false

    if "--benchmark-auto" in OS.get_cmdline_user_args():
        if headless:
            push_error("[AutoBenchmark] Graphical mode required")
            get_tree().quit(1)
            return

        var benchmark = preload(
            "res://scripts/debug/automated_benchmark.gd"
        ).new()

        add_child(benchmark)
        await benchmark.run(world)
        return

    if (
        OS.is_debug_build()
        and "--test-security-alert" in OS.get_cmdline_user_args()
    ):
        var mission_service = world.get_node("MissionService")

        mission_service.computer_security.schedule_blocked_threat(
            "debug:security-threat",
            5.0
        )

        print("[Debug] Security alert test enabled.")

    get_tree().paused = false

    print(
        "[Startup] Ready in ",
        Time.get_ticks_msec() - started,
        " ms"
    )


func report_city_progress(value: float, message: String = "Gerando a cidade...") -> void:
    if is_instance_valid(loading_screen):
        loading_screen.update_progress(value, message)


func use_incremental_startup() -> bool:
    var args := OS.get_cmdline_user_args()
    return (
        is_loading and get_tree().paused
        and is_instance_valid(loading_screen)
        and DisplayServer.get_name() != "headless"
        and "--benchmark-auto" not in args
        and "--benchmark" not in args
        and "--disable-incremental-city-loading" not in args
    )


func _prefetch_startup_resources() -> void:
    # These scenes were previously loaded synchronously by the NPC spawners.
    # Keep resources alive until their ordinary owners have acquired them.
    var paths: Array[String] = [
        "res://scenes/npcs/npc_rafael.tscn",
        "res://scenes/npcs/npc_roberto.tscn",
        "res://scenes/npcs/npc_camila.tscn",
        "res://scenes/npcs/npc_daniel.tscn",
        "res://scenes/npcs/npc_marcos.tscn",
        "res://scenes/npcs/isabela.tscn",
        "res://scenes/npcs/lucas.tscn",
        "res://scenes/environment/nightclub/outdoor_lounge.tscn",
        "res://assets/audio/npcs/daniel/guitar_idle.wav"
    ]
    for index in range(1, 12):
        paths.append("res://assets/audio/player/footstep_%02d.wav" % index)
    for index in range(1, 8):
        paths.append("res://assets/audio/animals/dog/bark_%02d.wav" % index)

    loading_screen.update_progress(30.0, "Preparando personagens e sons...")
    for path in paths:
        if not ResourceLoader.exists(path):
            continue
        var started := Time.get_ticks_msec()
        if ResourceLoader.load_threaded_request(path, "", false) != OK:
            continue
        while true:
            var status := ResourceLoader.load_threaded_get_status(path)
            if status == ResourceLoader.THREAD_LOAD_LOADED:
                var resource := ResourceLoader.load_threaded_get(path)
                if resource != null:
                    startup_resources.append(resource)
                break
            if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
                break
            await get_tree().process_frame
        if "--profile-startup-frames" in OS.get_cmdline_user_args():
            print("[StartupPrefetch] ", path.get_file(), " | ", Time.get_ticks_msec() - started, " ms")
        # One resource at a time; allow the UI to draw even on a cache hit.
        await get_tree().process_frame


func _suspend_world_rendering() -> void:
    if "--disable-startup-render-isolation" in OS.get_cmdline_user_args():
        return
    startup_viewport = get_viewport()
    startup_previous_disable_3d = startup_viewport.disable_3d
    startup_viewport.disable_3d = true
    print("[StartupRender] 3D suspended during construction")


func _resume_world_rendering() -> void:
    if is_instance_valid(startup_viewport):
        startup_viewport.disable_3d = startup_previous_disable_3d
        startup_viewport = null
        print("[StartupRender] 3D restored for warmup")


func _open_main_menu() -> void:
    var args := OS.get_cmdline_user_args()

    if (
        DisplayServer.get_name() == "headless"
        or "--skip-main-menu" in args
        or "--benchmark-auto" in args
        or "--benchmark" in args
    ):
        start_game()
        return

    var current := get_tree().current_scene

    if current == null:
        is_loading = false
        return

    if current.scene_file_path != "res://scenes/core/bootstrap.tscn":
        is_loading = false
        return

    is_loading = false
    set_process(false)

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    var menu_scene := load(
        "res://scenes/ui/menu/main_menu.tscn"
    ) as PackedScene

    if menu_scene == null:
        push_error("[MainMenu] Unable to load menu")
        start_game()
        return

    var main_menu := menu_scene.instantiate()

    main_menu.connect(
        "new_game_requested",
        _on_new_game_requested.bind(main_menu),
        CONNECT_ONE_SHOT
    )

    current.add_child(main_menu)

    print("[MainMenu] Ready. World not loaded.")


func _on_new_game_requested(main_menu: Node) -> void:
    main_menu.queue_free()

    await get_tree().process_frame

    is_loading = true
    startup_last_frame_usec = 0

    set_process(
        "--profile-startup-frames"
        in OS.get_cmdline_user_args()
    )

    start_game()
