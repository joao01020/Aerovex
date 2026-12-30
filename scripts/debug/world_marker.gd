extends CanvasLayer

var point_count := 0
var mark_requested := false
var crosshair: Control


func _ready() -> void:
    layer = 100

    crosshair = Control.new()
    crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(crosshair)

    crosshair.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    crosshair.draw.connect(draw_crosshair)
    crosshair.resized.connect(crosshair.queue_redraw)


func draw_crosshair() -> void:
    var center := crosshair.size * 0.5

    crosshair.draw_circle(
        center,
        3.0,
        Color.WHITE
    )


func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_F10:
                mark_requested = true


func _physics_process(_delta: float) -> void:
    if not mark_requested:
        return

    mark_requested = false
    mark_point()


func mark_point() -> void:
    var camera := get_viewport().get_camera_3d()

    if not is_instance_valid(camera):
        return

    var center := get_viewport().get_visible_rect().size * 0.5
    var origin := camera.project_ray_origin(center)
    var direction := camera.project_ray_normal(center)

    var query := PhysicsRayQueryParameters3D.create(
        origin,
        origin + direction * 1000.0
    )

    query.collide_with_areas = false

    var result := camera.get_world_3d().direct_space_state.intersect_ray(
        query
    )

    if result.is_empty():
        print("[WorldMarker] No surface detected")
        return

    var point: Vector3 = result["position"]

    point_count += 1

    print(
        "[WorldMarker] Point %02d | X=%.3f Y=%.3f Z=%.3f"
        % [point_count, point.x, point.y, point.z]
    )
