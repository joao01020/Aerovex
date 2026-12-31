extends SceneTree
const Marker = preload("res://scripts/ui/collectible_brackets.gd")

class Pickup extends StaticBody3D:
    signal collected(item_id: String)
    var available := true
    func can_interact() -> bool: return available

func _initialize() -> void:
    call_deferred("_run")

func check(value: bool, description: String) -> bool:
    if not value:
        printerr("FAIL: ", description)
        quit(1)
        return false
    print("PASS: ", description)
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
    var item := Pickup.new()
    item.scale = Vector3.ONE * 0.05
    view.add_child(item)
    var marker := Marker.new()
    item.add_child(marker)
    marker.configure(item)
    await process_frame
    if not check(marker.visible and marker.pulse != null, "nearby marker and pulse"): return
    if not check(is_equal_approx(marker.global_position.y, Marker.HEIGHT) and marker.global_basis.is_equal_approx(Basis.IDENTITY), "world size unaffected by pickup scaling"): return
    if not check(not marker.no_depth_test and not marker.shaded and marker.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "depth, unshaded and shadowless"): return
    var img := marker.texture.get_image()
    if not check(img.get_pixel(17, 17).a > 0.9 and img.get_pixel(48, 48).a < 0.01 and img.get_pixel(21, 17).a > 0.9 and img.get_pixel(13, 17).a > 0.0, "four corners with transparent center and baked halo"): return
    camera.position = Vector3(0, 0, 10)
    marker._refresh()
    if not check(not marker.visible and marker.pulse == null, "out of range stops animation"): return
    camera.position = Vector3(0, 1.5, 2)
    marker._refresh()
    if not check(marker.visible, "nearby again"): return
    item.available = false
    marker._refresh()
    if not check(not marker.visible, "unavailable pickup hides marker"): return
    item.available = true
    marker._refresh()
    var drone_camera := Camera3D.new()
    drone_camera.name = "DroneCamera"
    view.add_child(drone_camera)
    drone_camera.make_current()
    marker._refresh()
    if not check(not marker.visible, "drone mode does not show equipment marker"): return
    camera.make_current()
    marker._refresh()
    if not check(marker.visible, "player view restores marker"): return
    item.collected.emit("board-001")
    if not check(not marker.visible and marker.poll.is_stopped() and marker.pulse == null, "collection immediately hides and stops marker"): return
    await process_frame
    if not check(not is_instance_valid(marker), "collected marker freed"): return
    view.free()
    print("COLLECTIBLE_BRACKETS_OK")
    quit()
