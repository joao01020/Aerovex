extends SceneTree
const Point = preload("res://scripts/ui/interaction_point.gd")

class Interactable extends StaticBody3D:
    var available := true
    func can_interact() -> bool: return available

class DesktopStub extends Node:
    var desktop_open := false
    func _ready(): add_to_group("computer_desktop")

class SleepStub extends Node:
    var sleeping := false
    func _ready(): add_to_group("sleep_service")

func _initialize() -> void:
    call_deferred("_run")

func check(value: bool, label: String) -> bool:
    if not value:
        printerr("FAIL: ", label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func _run() -> void:
    var view := SubViewport.new()
    view.size = Vector2i(1280, 720)
    root.add_child(view)
    var camera := Camera3D.new()
    camera.name = "PlayerCamera"
    view.add_child(camera)
    camera.position = Vector3(0, 1.5, 2)
    camera.make_current()
    var desktop := DesktopStub.new()
    var sleep := SleepStub.new()
    view.add_child(desktop)
    view.add_child(sleep)
    var points: Array[Point] = []
    var objects: Array[Interactable] = []
    for kind in ["computer", "radio", "bed"]:
        var target := Interactable.new()
        view.add_child(target)
        target.position.x = float(objects.size()) * 0.4
        var shape := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = Vector3(0.4, 0.4, 0.4)
        shape.shape = box
        shape.position.y = 0.3
        target.add_child(shape)
        var point := Point.new()
        target.add_child(point)
        point.configure_point(target, kind)
        points.append(point)
        objects.append(target)
    await process_frame
    var manager = get_first_node_in_group(Point.MANAGER_GROUP)
    if not check(get_nodes_in_group(Point.MANAGER_GROUP).size() == 1 and manager.markers.size() == 3, "single proximity manager handles all three"): return
    if not check(points[0].poll == null and points[1].poll == null and points[2].poll == null, "no individual timers"): return
    if not check(points[0].visible and points[1].visible and points[2].visible, "three nearby objects visible"): return
    if not check(
        points[0].texture == points[1].texture,
        "computer and radio share blue texture"
    ): return

    if not check(
        points[2].texture != null
        and points[2].texture != points[0].texture,
        "bed uses dedicated sleep icon"
    ): return

    if not check(
        points[2].point_kind == "bed",
        "bed animation selected"
    ): return

    if not check(
        points[2].pulse != null,
        "bed floating animation active"
    ): return
    if not check(is_equal_approx(points[0].global_position.y, 0.6), "anchor above actual collider"): return
    var img := points[0].texture.get_image()
    if not check(img.get_pixel(48,48).a > 0.9 and img.get_pixel(68,48).a > 0.0 and img.get_pixel(0,0).a == 0.0, "soft halo and transparent background"): return
    desktop.desktop_open = true
    manager._tick()
    if not check(not points[0].visible and not points[1].visible and not points[2].visible, "desktop hides markers"): return
    desktop.desktop_open = false
    sleep.sleeping = true
    manager._tick()
    if not check(not points[2].visible and points[2].pulse == null, "sleep hides markers and pauses tween"): return
    sleep.sleeping = false
    manager._tick()
    if not check(points[0].visible and points[2].visible, "world returns markers"): return
    points[1].suppress_for(0.8)
    manager._tick()
    if not check(not points[1].visible and points[0].visible, "radio toggle suppresses only radio temporarily"): return
    points[1].suppressed_until = 0
    manager._tick()
    if not check(points[1].visible, "radio marker returns for switching off"): return
    objects[2].available = false
    manager._tick()
    if not check(not points[2].visible, "unavailable bed hides"): return
    camera.position = Vector3(0, 0, 8)
    manager._tick()
    if not check(not points[0].visible and points[0].pulse == null and not points[1].visible, "distance stops animations"): return
    for target in objects:
        target.queue_free()
    await process_frame
    await process_frame
    manager._tick()
    if not check(manager.markers.is_empty() and manager.timer.is_stopped(), "manager stops when empty"): return
    view.free()
    print("INTERACTION_POINTS_OK")
    quit()
