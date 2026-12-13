extends Node

const SAMPLE_DURATION: float = 10.0
const WARMUP_DURATION: float = 5.0

var elapsed: float = 0.0
var warmup: float = 0.0
var last_frame_usec: int = 0

var frame_times: Array[float] = []
var draw_calls: Array[float] = []
var primitives: Array[float] = []
var rendered_objects: Array[float] = []


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS

    if "--benchmark" not in OS.get_cmdline_user_args():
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
