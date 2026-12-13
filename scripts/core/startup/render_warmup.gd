extends Node

signal progress_changed(value: float)

const FRAMES_PER_VIEW: int = 3
const VIEW_COUNT: int = 8


func prepare(world: Node3D) -> void:
    var viewport := world.get_viewport()
    var original_camera := viewport.get_camera_3d()

    if original_camera == null:
        return

    var origin := original_camera.global_position

    var camera := Camera3D.new()
    camera.name = "WarmupCamera"
    camera.fov = 90.0
    camera.near = 0.1
    camera.far = original_camera.far

    world.add_child(camera)
    camera.make_current()

    var completed := 0
    var total := VIEW_COUNT * 2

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

            for frame in range(FRAMES_PER_VIEW):
                await RenderingServer.frame_post_draw

            completed += 1

            progress_changed.emit(
                float(completed) / float(total)
            )

    original_camera.make_current()
    camera.queue_free()

    await RenderingServer.frame_post_draw
