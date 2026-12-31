extends SceneTree
const Marker = preload("res://scripts/ui/drone_collectible_diamond.gd")

class Drone extends RigidBody3D:
    var stored := false
    var collectable := true
    func is_stored() -> bool: return stored
    func can_be_collected() -> bool: return collectable and not stored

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
    camera.position = Vector3(0, 1.6, 3)
    camera.make_current()
    var drone := Drone.new()
    drone.freeze = true
    view.add_child(drone)
    var marker := Marker.new()
    drone.add_child(marker)
    marker.configure_drone(drone)
    await process_frame
    if not check(marker.visible and marker.pulse != null, "available drone displays diamond"): return
    if not check(is_equal_approx(marker.global_position.y, Marker.DRONE_HEIGHT), "floating above drone"): return
    var img := marker.texture.get_image()
    if not check(img.get_pixel(48,48).a > 0.9 and img.get_pixel(48,17).a > 0.0 and img.get_pixel(17,17).a == 0.0, "diamond with baked glow"): return
    if not check(not marker.no_depth_test and not marker.shaded and marker.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "depth and low cost"): return
    camera.position = Vector3(0, 0, 9)
    marker._refresh()
    if not check(not marker.visible and marker.pulse == null, "out of range stops animation"): return
    camera.position = Vector3(0, 1.6, 3)
    marker._refresh()
    drone.stored = true
    marker._refresh()
    if not check(not marker.visible and marker.pulse == null and is_instance_valid(marker), "stored drone hides without freeing"): return
    drone.stored = false
    drone.position = Vector3(1, 0, 0)
    marker._refresh()
    if not check(marker.visible and marker.global_position.is_equal_approx(drone.position + Vector3.UP * Marker.DRONE_HEIGHT), "redeployed drone restores marker at new position"): return
    drone.collectable = false
    marker._refresh()
    if not check(not marker.visible and marker.pulse == null, "flying or unavailable drone hides"): return
    drone.collectable = true
    var drone_camera := Camera3D.new()
    drone_camera.name = "DroneCamera"
    view.add_child(drone_camera)
    drone_camera.make_current()
    marker._refresh()
    if not check(not marker.visible, "drone view hides marker"): return
    camera.make_current()
    marker._refresh()
    if not check(marker.visible, "player view restores marker"): return
    drone.queue_free()
    await process_frame
    await process_frame
    if not check(not is_instance_valid(marker), "drone deletion frees marker"): return
    view.free()
    print("DRONE_DIAMOND_OK")
    quit()
