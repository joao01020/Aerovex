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


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("start_game")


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

    var result := get_tree().change_scene_to_file(WORLD_PATH)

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

    if not skip_warmup:
        loading_screen.update_progress(
            40.0,
            "Preparando recursos gráficos..."
        )

        var warmup := RenderWarmup.new()
        add_child(warmup)

        warmup.progress_changed.connect(
            func(value: float) -> void:
                loading_screen.update_progress(
                    40.0 + value * 55.0,
                    "Preparando recursos gráficos..."
                )
        )

        await warmup.prepare(world)
        warmup.queue_free()

    if is_instance_valid(loading_screen):
        loading_screen.update_progress(
            100.0,
            "Concluído"
        )

        await RenderingServer.frame_post_draw
        loading_screen.queue_free()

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
