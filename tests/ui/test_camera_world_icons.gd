extends SceneTree
const Icons = preload("res://scripts/ui/camera_world_icons.gd")
const Scanner = preload("res://scripts/network/network_scanner.gd")

class RadarFixture extends Node:
    var cameras: Dictionary = {}
    var reads := 0
    func get_camera_ids() -> Array:
        return cameras.keys()
    func get_camera_information(id: String) -> Dictionary:
        reads += 1
        return cameras.get(id, {})
    func scan_networks(_position: Vector3) -> Array[Dictionary]:
        return []

# Exercise the same results_updated contract as the real scanner HUD.
class Harness extends CanvasLayer:
    var scanner := Scanner.new()
    var radar: RadarFixture
    var observer: Node3D
    var icons: Icons
    func _ready() -> void:
        scanner.results_updated.connect(sync)
    func sync() -> void:
        if not scanner.active or not is_instance_valid(observer):
            if is_instance_valid(icons):
                icons.clear_icons()
            return
        if not is_instance_valid(icons):
            icons = Icons.new()
            add_child(icons)
        icons.synchronize(radar, observer.global_position)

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
    var radar := RadarFixture.new()
    view.add_child(radar)
    radar.cameras = {
        "near": {"position": Vector3(2, 3, 0), "direction": Vector3(0, 0, 1), "powered": true, "exposure_ratio": 0.0},
        "off": {"position": Vector3(5, 4, 0), "direction": Vector3.DOWN, "powered": false, "exposure_ratio": 1.0},
        "far": {"position": Vector3(100, 3, 0), "direction": Vector3.LEFT, "powered": true},
        "invalid": {"powered": true},
        "alert": {"position": Vector3(9, 3, 0), "powered": true, "exposure_ratio": 0.8}
    }
    var player := Node3D.new()
    player.name = "Player"
    view.add_child(player)
    var drone := Node3D.new()
    drone.name = "Drone"
    view.add_child(drone)
    drone.position = Vector3(100, 3, 0)
    var hud := Harness.new()
    hud.radar = radar
    hud.observer = player
    view.add_child(hud)
    if not check(hud.icons == null and radar.reads == 0, "no allocations or radar reads while scanner off"): return
    hud.scanner.start()
    hud.scanner.update(0.0, player.global_position, radar)
    var icons := hud.icons
    if not check(is_instance_valid(icons) and icons.visible_count == 3 and icons.visible, "ESP32 reveals nearby valid cameras"): return
    if not check(icons.pool[0].global_position.is_equal_approx(Vector3(2, 2.6, 0.4)), "horizontal camera anchor forward and below"): return
    if not check(icons.pool[1].global_position.is_equal_approx(Vector3(5, 3.35, 0)), "downward dome camera anchor below ceiling"): return
    if not check(icons.pool[2].global_position.is_equal_approx(Vector3(9, 2.45, 0)), "missing direction uses safe downward fallback"): return
    if not check(is_equal_approx(icons.pool[0].pixel_size, 0.0065 * 0.8), "20 percent smaller sprite"): return
    if not check(icons._icon_anchor(Vector3.ZERO, Vector3.RIGHT * 3.0).is_equal_approx(Vector3(0.4, -0.4, 0.0)), "non-unit direction normalized"): return
    if not check(icons._icon_anchor(Vector3.ZERO, Vector3.UP).y < 0.0, "upward direction never pushes icon into ceiling"): return
    if not check(icons._icon_anchor(Vector3.ZERO, Vector3(INF, 0, 0)).is_equal_approx(Vector3(0, -0.55, 0)), "invalid direction uses finite fallback"): return
    if not check(icons.pool[0].modulate == Icons.ACTIVE_TINT and icons.pool[1].modulate == Icons.OFF_TINT, "active red and disabled gray"): return
    if not check(icons.pool[2].modulate.a >= 0.55 and icons.pool[2].modulate.a <= 1.0 and icons.pool[2].modulate.r == Icons.ACTIVE_TINT.r, "exposure uses red pulse"): return
    if not check(icons.pool[0].texture == icons.pool[2].texture and not icons.pool[0].no_depth_test and not icons.pool[0].shaded, "shared texture and depth testing"): return
    if not check(icons.get_world_3d() == player.get_world_3d(), "3D layer shares game world"): return
    var before := radar.reads
    hud.scanner.update(0.1, player.global_position, radar)
    if not check(radar.reads == before, "no reads between existing scanner updates"): return
    hud.scanner.stop()
    if not check(not icons.visible and icons.visible_count == 0 and not icons.pool[0].visible, "stop hides icons immediately"): return
    if not check(radar.reads == before, "stop does not query radar"): return
    hud.observer = drone
    hud.scanner.start()
    hud.scanner.update(0.0, drone.global_position, radar)
    if not check(icons.visible_count == 1 and icons.pool[0].global_position.is_equal_approx(Vector3(99.6, 2.6, 0)), "drone observer uses its own position"): return
    if not check(icons.pool.size() == 3 and not icons.pool[1].visible, "pool reused when changing observer"): return
    for i in range(50):
        radar.cameras["extra_%02d" % i] = {"position": Vector3(100 + float(i) * 0.1, 3, 0), "powered": true}
    hud.scanner.update(0.25, drone.global_position, radar)
    if not check(icons.visible_count == Icons.MAX_ICONS and icons.pool.size() == Icons.MAX_ICONS, "nearest-camera rendering capped"): return
    radar.cameras.clear()
    hud.scanner.update(0.25, drone.global_position, radar)
    if not check(icons.visible_count == 0 and not icons.visible and icons.pool.size() == Icons.MAX_ICONS, "empty radar hides pooled icons"): return
    hud.scanner.stop()
    var ref: WeakRef = weakref(icons)
    view.queue_free()
    await process_frame
    await process_frame
    if not check(ref.get_ref() == null, "layer released with HUD"): return
    ref = null
    print("CAMERA_WORLD_ICONS_OK")
    quit()
