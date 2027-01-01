extends Node

signal progress_changed(value: float)

const FRAMES_PER_VIEW: int = 3
const VIEW_COUNT: int = 8

const RESIDENCE_EXIT_VIEWS: int = 4

const COMMERCIAL_VIEW_COUNT: int = 4
const COMMERCIAL_WARMUP_POSITION := Vector3(-54.0, 3.0, 18.0)

const RESIDENCE_EXIT_POINTS: Array[Vector3] = [
    Vector3(26.3, 1.7, -0.2),
    Vector3(21.7, 1.7, -0.5)
]


const STAGED_PROGRESS_SHARE := 0.30
const INITIAL_BATCH_SIZE := 6
const MAX_BATCH_SIZE := 24
const SLICE_BUDGET_USEC := 6000

var staged_progress_share := 0.0
var staged_originals: Array[Dictionary] = []


func _exit_tree() -> void:
    # Defensive recovery if the temporary warmup node is freed early.
    for entry in staged_originals:
        _restore_visual(entry)
    staged_originals.clear()


func prepare(world: Node3D, original_camera_mask: int = -1) -> void:
    var viewport := world.get_viewport()
    var original_camera := viewport.get_camera_3d()

    if original_camera == null:
        return

    var subway := world.get_node_or_null("SubwayStation")

    var restore_subway_state := (
        subway != null
        and subway.has_method("set_interiors_visible")
        and bool(subway.get("culling_enabled"))
    )

    var initial_subway_visible: bool = true

    if restore_subway_state:
        await get_tree().process_frame
        await RenderingServer.frame_post_draw

        initial_subway_visible = bool(
            subway.get("interiors_visible")
        )

    var origin := original_camera.global_position

    var camera := Camera3D.new()
    camera.name = "WarmupCamera"
    camera.fov = 90.0
    camera.near = 0.1
    camera.far = original_camera.far

    var staged := original_camera_mask >= 0
    var warmup_mask := camera.cull_mask
    if staged:
        camera.cull_mask = 0

    world.add_child(camera)
    camera.make_current()

    if staged:
        # Gameplay camera is now inactive; restore its exact original mask.
        original_camera.cull_mask = original_camera_mask
        staged_progress_share = STAGED_PROGRESS_SHARE
        await _prepare_geometry_batches(world, camera, origin, warmup_mask)
        camera.cull_mask = warmup_mask

    var completed := 0
    var total := VIEW_COUNT * 2

    var prepare_subway := (
        "--enable-subway-warmup"
        in OS.get_cmdline_user_args()
        and is_instance_valid(subway)
    )

    if prepare_subway:
        total += 12

    var prepare_commercial := (
        "--disable-commercial-warmup"
        not in OS.get_cmdline_user_args()
    )

    if prepare_commercial:
        total += COMMERCIAL_VIEW_COUNT

    var prepare_residence_exit := (
        "--disable-residence-exit-warmup"
        not in OS.get_cmdline_user_args()
    )

    if prepare_residence_exit:
        total += (
            RESIDENCE_EXIT_POINTS.size()
            * RESIDENCE_EXIT_VIEWS
        )

    for height in [0.0, 35.0]:
        camera.global_position = origin + Vector3(
            0.0, height, 0.0
        )

        for index in range(VIEW_COUNT):
            var angle := TAU * float(index) / VIEW_COUNT

            var direction := Vector3(
                sin(angle),
                -0.45 if height > 0.0 else 0.0,
                cos(angle)
            )

            camera.look_at(
                camera.global_position + direction,
                Vector3.UP
            )

            camera.reset_physics_interpolation()

            await _render_view("base", index, height)

            completed += 1

            _emit_view_progress(completed, total)

    if prepare_commercial:
        await warmup_commercial_district(
            camera,
            completed,
            total
        )

        completed += COMMERCIAL_VIEW_COUNT

    if prepare_residence_exit:
        await warmup_residence_exit(
            world,
            camera,
            completed,
            total
        )

    if prepare_residence_exit:
        completed += (
            RESIDENCE_EXIT_POINTS.size()
            * RESIDENCE_EXIT_VIEWS
        )

    if prepare_subway:
        await warmup_subway(
            subway, camera, completed, total
        )

    original_camera.make_current()
    camera.queue_free()

    if restore_subway_state and is_instance_valid(subway):
        subway.call(
            "set_interiors_visible",
            initial_subway_visible
        )

        print(
            "[WarmupState] Subway visibility restored: ",
            initial_subway_visible
        )

    await get_tree().process_frame
    await RenderingServer.frame_post_draw


func warmup_residence_exit(
    world: Node3D,
    camera: Camera3D,
    completed: int,
    total: int
) -> void:
    var started := Time.get_ticks_msec()

    var player_camera := world.get_node_or_null(
        "Player/Head/PlayerCamera"
    ) as Camera3D

    if player_camera != null:
        camera.fov = player_camera.fov
        camera.near = player_camera.near
        camera.far = player_camera.far
        camera.cull_mask = player_camera.cull_mask
        camera.keep_aspect = player_camera.keep_aspect
        camera.environment = player_camera.environment
        camera.attributes = player_camera.attributes

    var views := 0

    for point in RESIDENCE_EXIT_POINTS:
        camera.global_position = point

        for index in range(RESIDENCE_EXIT_VIEWS):
            var angle := (
                -PI * 0.5
                + TAU * float(index) / RESIDENCE_EXIT_VIEWS
            )

            var direction := Vector3(
                sin(angle),
                0.0,
                cos(angle)
            )

            camera.look_at(
                point + direction,
                Vector3.UP
            )

            camera.reset_physics_interpolation()

            await _render_view("residence", index, point.y)

            views += 1
            completed += 1

            _emit_view_progress(completed, total)

    print(
        "[ResidenceWarmup] Views: ", views,
        " | Time: ",
        Time.get_ticks_msec() - started,
        " ms"
    )


func warmup_commercial_district(
    camera: Camera3D,
    completed: int,
    total: int
) -> void:
    var started := Time.get_ticks_msec()
    var previous_far := camera.far

    camera.far = 600.0
    camera.global_position = COMMERCIAL_WARMUP_POSITION

    for index in range(COMMERCIAL_VIEW_COUNT):
        var angle := (
            TAU * float(index) / COMMERCIAL_VIEW_COUNT
        )

        var direction := Vector3(
            sin(angle),
            0.0,
            -cos(angle)
        )

        camera.look_at(
            camera.global_position + direction,
            Vector3.UP
        )

        camera.reset_physics_interpolation()

        await _render_view("commercial", index, COMMERCIAL_WARMUP_POSITION.y)

        completed += 1

        _emit_view_progress(completed, total)

    camera.far = previous_far

    print(
        "[CommercialWarmup] Views: ", COMMERCIAL_VIEW_COUNT,
        " | Time: ",
        Time.get_ticks_msec() - started,
        " ms"
    )


func _render_view(phase: String, index: int, height: float) -> void:
    var profiling := "--profile-startup-frames" in OS.get_cmdline_user_args()
    for frame in range(FRAMES_PER_VIEW):
        var started := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        var elapsed := Time.get_ticks_usec() - started
        if profiling and elapsed >= 100000:
            print("[StartupWarmup] ", phase, " view=", index, " height=", height, " frame=", frame, " | ", elapsed / 1000.0, " ms")


func _emit_view_progress(completed: int, total: int) -> void:
    progress_changed.emit(
        staged_progress_share
        + (1.0 - staged_progress_share) * float(completed) / float(maxi(1, total))
    )


func _prepare_geometry_batches(
    world: Node3D,
    camera: Camera3D,
    origin: Vector3,
    warmup_mask: int
) -> void:
    # No geometry is deleted or duplicated. Only render layers are changed,
    # and all original masks are restored before the regular full-view warmup.
    # World and actors remain paused.
    var pending: Array[Dictionary] = []
    staged_originals.clear()
    var slice_started := Time.get_ticks_usec()
    var started := Time.get_ticks_msec()

    for node in world.find_children("*", "GeometryInstance3D", true, false):
        if not is_instance_valid(node):
            continue
        var visual := node as GeometryInstance3D
        if visual.get_world_3d() != world.get_world_3d():
            continue
        if visual.layers == 0 or (visual.layers & warmup_mask) == 0:
            continue

        var entry := {
            "id": visual.get_instance_id(),
            "layers": visual.layers,
            "bounds": visual.global_transform * visual.get_aabb()
        }
        staged_originals.append(entry)
        pending.append(entry)
        visual.layers = 0

        if Time.get_ticks_usec() - slice_started >= SLICE_BUDGET_USEC:
            await get_tree().process_frame
            slice_started = Time.get_ticks_usec()

    print("[StartupBatch] Geometry queued: ", staged_originals.size())
    camera.global_position = origin
    var batch_size := INITIAL_BATCH_SIZE
    var profiling := "--profile-startup-frames" in OS.get_cmdline_user_args()

    # Measured stalls were in the ground-level views. Stage these first;
    # the unchanged full ground, aerial, commercial and residence views follow.
    for index in range(VIEW_COUNT):
        camera.cull_mask = 0
        var angle := TAU * float(index) / VIEW_COUNT
        camera.look_at(
            origin + Vector3(sin(angle), 0, cos(angle)), Vector3.UP
        )
        camera.reset_physics_interpolation()

        var planes := camera.get_frustum()
        var inner := origin - camera.global_transform.basis.z * (
            (camera.near + camera.far) * 0.5
        )

        var candidates: Array[Dictionary] = []
        var remaining: Array[Dictionary] = []
        slice_started = Time.get_ticks_usec()

        for entry in pending:
            var visual := instance_from_id(int(entry["id"])) as GeometryInstance3D
            if not is_instance_valid(visual):
                continue

            if (
                visual.is_visible_in_tree()
                and _bounds_in_frustum(entry["bounds"], planes, inner)
            ):
                candidates.append(entry)
            else:
                remaining.append(entry)

            if Time.get_ticks_usec() - slice_started >= SLICE_BUDGET_USEC:
                await get_tree().process_frame
                slice_started = Time.get_ticks_usec()

        pending = remaining
        camera.cull_mask = warmup_mask

        var cursor := 0
        while cursor < candidates.size():
            var end := mini(cursor + batch_size, candidates.size())
            for i in range(cursor, end):
                _restore_visual(candidates[i])

            var frame_started := Time.get_ticks_usec()
            await RenderingServer.frame_post_draw
            var elapsed := Time.get_ticks_usec() - frame_started

            if profiling and elapsed >= 50000:
                print("[StartupBatch] view=", index, " count=", end - cursor,
                    " | ", elapsed / 1000.0, " ms")

            # Reduce the next group after a slow frame, grow only on cheap ones.
            if elapsed > 42000:
                batch_size = maxi(1, int(batch_size / 2.0))
            elif elapsed < 24000:
                batch_size = mini(MAX_BATCH_SIZE, batch_size + 3)

            cursor = end
            progress_changed.emit(
                STAGED_PROGRESS_SHARE * (
                    float(index) + float(cursor) / float(maxi(1, candidates.size()))
                ) / float(VIEW_COUNT)
            )

        progress_changed.emit(
            STAGED_PROGRESS_SHARE * float(index + 1) / float(VIEW_COUNT)
        )

    # Restore every remaining original layer, including hidden or occluded
    # geometry, with the camera masked while the restoration is in progress.
    camera.cull_mask = 0
    slice_started = Time.get_ticks_usec()
    for entry in staged_originals:
        _restore_visual(entry)
        if Time.get_ticks_usec() - slice_started >= SLICE_BUDGET_USEC:
            await get_tree().process_frame
            slice_started = Time.get_ticks_usec()

    print("[StartupBatch] Restored ", staged_originals.size(), " geometry masks | ",
        Time.get_ticks_msec() - started, " ms")
    staged_originals.clear()
    # The existing full warmup follows with the original scene state.


func _restore_visual(entry: Dictionary) -> void:
    var visual := instance_from_id(int(entry["id"])) as GeometryInstance3D
    if is_instance_valid(visual):
        var original_mask := int(entry["layers"])
        if visual.layers != original_mask:
            visual.layers = original_mask


func _bounds_in_frustum(bounds: AABB, planes: Array[Plane], inner: Vector3) -> bool:
    # Conservative AABB/frustum intersection, including large meshes that
    # straddle the frustum. Determine the interior sign from a known point.
    if bounds.size.is_zero_approx():
        return true
    var center := bounds.get_center()
    var half := bounds.size * 0.5
    for plane in planes:
        var radius := plane.normal.abs().dot(half) + 0.1
        var side := 1.0 if plane.distance_to(inner) >= 0.0 else -1.0
        if plane.distance_to(center) * side < -radius:
            return false
    return true


# Optional subway rendering preparation.
func warmup_subway(
    subway: Node3D,
    camera: Camera3D,
    completed: int,
    total: int
) -> void:
    var started := Time.get_ticks_msec()

    var previous_processing := subway.is_processing()
    var previous_visibility := bool(
        subway.get("interiors_visible")
    )

    subway.set_process(false)
    subway.call("set_interiors_visible", true)

    var points: Array[Vector3] = [
        Vector3(0.0, 1.7, -6.0),
        Vector3(0.0, -2.3, 6.0),
        Vector3(0.0, -7.0, 35.0)
    ]

    var views := 0

    for point in points:
        camera.global_position = subway.to_global(point)

        for index in range(4):
            var angle := TAU * float(index) / 4.0

            var direction := Vector3(
                sin(angle), 0.0, cos(angle)
            )

            camera.look_at(
                camera.global_position + direction,
                Vector3.UP
            )

            camera.reset_physics_interpolation()

            await _render_view(
                "subway", index, point.y
            )

            views += 1
            completed += 1

            _emit_view_progress(completed, total)

    subway.call(
        "set_interiors_visible",
        previous_visibility
    )

    subway.set_process(previous_processing)

    print(
        "[SubwayWarmup] Views: ", views,
        " | Time: ",
        Time.get_ticks_msec() - started,
        " ms"
    )
