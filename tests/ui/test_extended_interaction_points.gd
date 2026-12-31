extends SceneTree
const Point = preload("res://scripts/ui/interaction_point.gd")

class Fixture extends StaticBody3D:
    var available := true
    var checks := 0
    func can_interact() -> bool:
        checks += 1
        return available

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, label: String) -> bool:
    if not ok:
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
    camera.position = Vector3(0, 1.2, 2)
    camera.make_current()
    var markers: Array[Point] = []
    var objects: Array[Fixture] = []
    for kind in ["door", "tv", "switch", "generic"]:
        var target := Fixture.new()
        view.add_child(target)
        target.position.x = float(objects.size()) * 0.3
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = Vector3(1, 2, 0.10) if kind == "door" else Vector3(0.2, 0.2, 0.2)
        collider.shape = shape
        collider.position.y = 1.0
        target.add_child(collider)
        var marker := Point.new()
        target.add_child(marker)
        marker.configure_point(target, kind)
        markers.append(marker)
        objects.append(target)
    var manager = get_first_node_in_group(Point.MANAGER_GROUP)
    if not check(manager.markers.size() == 4 and get_nodes_in_group(Point.MANAGER_GROUP).size() == 1, "one manager for expanded objects"): return
    if not check(objects[0].checks == 1 and objects[1].checks == 1, "each registration checks only its own object"): return
    if not check(markers[0].visible and markers[1].visible and markers[2].visible and markers[3].visible, "all nearby points visible"): return
    if not check(markers[0].texture == markers[3].texture and markers[1].poll == null, "shared texture and timer"): return
    if not check(markers[0].global_position.z > 0.10 and is_equal_approx(markers[0].global_position.y, 1.24), "door indicator on near face at accessible height"): return
    camera.position.z = -2.0
    manager._tick()
    if not check(markers[0].global_position.z < -0.10, "point follows opposite side of door"): return
    objects[0].rotate_y(PI / 2.0)
    camera.position = Vector3(2, 1.2, 0)
    manager._tick()
    if not check(markers[0].global_position.x > 0.10 and absf(markers[0].global_position.z) < 0.01, "door point follows rotation"): return
    objects[0].available = false
    manager._tick()
    if not check(not markers[0].visible, "moving door unavailable"): return
    markers[1].suppress_for(0.8)
    manager._tick()
    if not check(not markers[1].visible and markers[2].visible, "TV toggle suppression is local"): return
    markers[1].suppressed_until = 0
    manager._tick()
    if not check(markers[1].visible, "TV point returns"): return
    camera.position = Vector3(0, 1.2, 20)
    manager._tick()
    if not check(not markers[1].visible and markers[1].pulse == null and not markers[2].visible, "distant points stop animation"): return
    view.free()
    print("EXTENDED_INTERACTION_POINTS_OK")
    quit()
