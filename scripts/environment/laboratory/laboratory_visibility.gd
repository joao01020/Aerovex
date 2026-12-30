extends Node

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const UPDATE_INTERVAL := 0.10
const SHOW_DISTANCE := 45.0
const HIDE_DISTANCE := 55.0
const SAFE_DISTANCE := 8.0
const HIDE_DELAY := 0.6

var interior: Node3D
var lighting: Node

var interior_visible := true
var elapsed := 0.0
var hidden_elapsed := 0.0

var portal_samples := PackedVector3Array()
var portal_center := Vector3.ZERO
var footprint: Rect2


func configure(target: Node3D) -> void:
    interior = target

    lighting = interior.get_node_or_null(
        "LaboratoryLighting"
    )

    var opening := Layout.entrance_rect()
    var center := opening.get_center()

    portal_center = Vector3(
        center.x,
        Layout.SURFACE_HEIGHT,
        center.y
    )

    footprint = Rect2(
        Vector2(Layout.POSITION.x, Layout.POSITION.z)
            - Layout.INTERIOR_SIZE * 0.5,
        Layout.INTERIOR_SIZE
    ).grow(2.0)

    # Sample the entrance volume conservatively.
    for x in [
        opening.position.x,
        center.x,
        opening.end.x
    ]:
        for z in [
            opening.position.y,
            center.y,
            opening.end.y
        ]:
            for y in [
                Layout.SURFACE_HEIGHT,
                Layout.SURFACE_HEIGHT + 3.4
            ]:
                portal_samples.append(Vector3(x, y, z))


func _process(delta: float) -> void:
    elapsed += delta

    if elapsed < UPDATE_INTERVAL:
        return

    var interval := elapsed
    elapsed = 0.0

    if not is_instance_valid(interior):
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        hidden_elapsed = 0.0
        set_interior_visible(true)
        return

    var position := camera.global_position
    var horizontal := Vector2(position.x, position.z)

    var underground := (
        position.y < Layout.SURFACE_HEIGHT
        and footprint.has_point(horizontal)
    )

    var distance := position.distance_to(portal_center)

    var limit := (
        HIDE_DISTANCE if interior_visible
        else SHOW_DISTANCE
    )

    var should_show := underground or distance <= SAFE_DISTANCE

    if not should_show and distance <= limit:
        should_show = entrance_in_view(camera)

    if should_show:
        hidden_elapsed = 0.0
        set_interior_visible(true)
    else:
        hidden_elapsed += interval

        if hidden_elapsed >= HIDE_DELAY:
            set_interior_visible(false)


func entrance_in_view(camera: Camera3D) -> bool:
    for point in portal_samples:
        if camera.is_position_in_frustum(point):
            return true

    return false


func set_interior_visible(value: bool) -> void:
    if interior_visible == value:
        return

    interior_visible = value
    interior.visible = value

    if is_instance_valid(lighting):
        lighting.set_rendering_enabled(value)

    print("[LaboratoryVisibility] Interior visible: ", value)
