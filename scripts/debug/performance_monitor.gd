extends Node

const SAMPLE_DURATION: float = 10.0
const WARMUP_DURATION: float = 5.0
const SLOW_FRAME_MS: float = 33.33
const PROFILE_INTERVAL_MS: int = 1000

var gameplay_profile: bool = false
var last_profile_msec: int = -1000
var slow_frame_count: int = 0
var peak_frame_ms: float = 0.0

var profile_previous_direction := Vector2.ZERO
var profile_previous_camera: Camera3D
var profile_yaw_travel: float = 0.0
var profile_frame_total: float = 0.0
var profile_frame_count: int = 0


var elapsed: float = 0.0
var warmup: float = 0.0
var last_frame_usec: int = 0

var frame_times: Array[float] = []
var draw_calls: Array[float] = []
var primitives: Array[float] = []
var rendered_objects: Array[float] = []


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS

    var args := OS.get_cmdline_user_args()
    gameplay_profile = "--profile-gameplay" in args

    if gameplay_profile:
        print("[GameplayProfile] Enabled")
        return

    if "--benchmark" not in args:
        set_process(false)
        return

    print("[Benchmark] Performance monitor enabled")


func _process(_delta: float) -> void:
    var startup := get_node_or_null("/root/StartupController")

    if startup != null and startup.get("is_loading"):
        last_frame_usec = 0
        return

    var now := Time.get_ticks_usec()

    if last_frame_usec == 0:
        last_frame_usec = now
        return

    var delta := float(now - last_frame_usec) / 1000000.0
    last_frame_usec = now

    if warmup < WARMUP_DURATION:
        warmup += delta
        return

    if delta <= 0.0:
        return

    if gameplay_profile:
        profile_gameplay(delta * 1000.0)
        return

    elapsed += delta

    frame_times.append(delta * 1000.0)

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

    if elapsed >= SAMPLE_DURATION:
        report()
        reset_samples()


func average(values: Array[float]) -> float:
    if values.is_empty():
        return 0.0

    var total: float = 0.0

    for value in values:
        total += value

    return total / values.size()


func report() -> void:
    if frame_times.is_empty():
        return

    var sorted := frame_times.duplicate()
    sorted.sort()

    var p95_index := clampi(
        ceili(sorted.size() * 0.95) - 1,
        0,
        sorted.size() - 1
    )

    var avg_frame := average(frame_times)

    print(
        "[Benchmark]",
        " FPS avg: %.2f" % (1000.0 / avg_frame),
        " | min: %.2f" % (1000.0 / sorted.back()),
        " | max: %.2f" % (1000.0 / sorted.front()),
        " | Frame: %.2f ms" % avg_frame,
        " | P95: %.2f ms" % sorted[p95_index],
        " | Draw calls: %.0f" % average(draw_calls),
        " | Primitives: %.0f" % average(primitives),
        " | Objects: %.0f" % average(rendered_objects),
        " | Nodes: %.0f" % Performance.get_monitor(
            Performance.OBJECT_NODE_COUNT
        )
    )


func reset_samples() -> void:
    elapsed = 0.0
    frame_times.clear()
    draw_calls.clear()
    primitives.clear()
    rendered_objects.clear()


func profile_gameplay(frame_ms: float) -> void:
    if frame_ms >= SLOW_FRAME_MS:
        slow_frame_count += 1

    peak_frame_ms = maxf(peak_frame_ms, frame_ms)

    profile_frame_total += frame_ms
    profile_frame_count += 1

    var active_camera := get_viewport().get_camera_3d()

    if is_instance_valid(active_camera):
        var forward := -active_camera.global_transform.basis.z

        var direction := Vector2(
            forward.x,
            forward.z
        ).normalized()

        if (
            active_camera == profile_previous_camera
            and not direction.is_zero_approx()
            and not profile_previous_direction.is_zero_approx()
        ):
            profile_yaw_travel += absf(rad_to_deg(
                profile_previous_direction.angle_to(direction)
            ))

        profile_previous_direction = direction
        profile_previous_camera = active_camera
    else:
        profile_previous_direction = Vector2.ZERO
        profile_previous_camera = null

    var now := Time.get_ticks_msec()

    if now - last_profile_msec < PROFILE_INTERVAL_MS:
        return

    last_profile_msec = now

    var camera := get_viewport().get_camera_3d()
    var camera_position: Variant = null
    var camera_path: String = ""

    if is_instance_valid(camera):
        var position := camera.global_position
        camera_position = {
            "x": snappedf(position.x, 0.1),
            "y": snappedf(position.y, 0.1),
            "z": snappedf(position.z, 0.1)
        }
        camera_path = str(camera.get_path())

    var metrics := {
        "timestamp_ms": now,

        "fps_avg": snappedf(
            float(profile_frame_count) * 1000.0 /
            maxf(profile_frame_total, 1.0),
            0.01
        ),

        "yaw_deg_s": snappedf(
            profile_yaw_travel * 1000.0 /
            maxf(profile_frame_total, 1.0),
            0.01
        ),
        "frame_ms": snappedf(frame_ms, 0.01),
        "peak_frame_ms": snappedf(peak_frame_ms, 0.01),
        "slow_frames": slow_frame_count,
        "fps": Engine.get_frames_per_second(),
        "camera": camera_path,
        "position": camera_position,
        "draw_calls": Performance.get_monitor(
            Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME
        ),
        "primitives": Performance.get_monitor(
            Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME
        ),
        "rendered_objects": Performance.get_monitor(
            Performance.RENDER_TOTAL_OBJECTS_IN_FRAME
        ),
        "process_ms": snappedf(
            Performance.get_monitor(
                Performance.TIME_PROCESS
            ) * 1000.0, 0.01
        ),
        "physics_ms": snappedf(
            Performance.get_monitor(
                Performance.TIME_PHYSICS_PROCESS
            ) * 1000.0, 0.01
        ),
        "texture_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.RENDER_TEXTURE_MEM_USED
            ) / 1048576.0, 0.01
        ),
        "video_memory_mib": snappedf(
            Performance.get_monitor(
                Performance.RENDER_VIDEO_MEM_USED
            ) / 1048576.0, 0.01
        )
    }

    print("[GameplayProfile] ", JSON.stringify(metrics))

    slow_frame_count = 0
    peak_frame_ms = 0.0

    profile_yaw_travel = 0.0
    profile_frame_total = 0.0
    profile_frame_count = 0
