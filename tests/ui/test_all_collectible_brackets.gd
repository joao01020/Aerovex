extends SceneTree
const Marker = preload("res://scripts/ui/collectible_brackets.gd")

class Collectible extends StaticBody3D:
    signal collected(item_id: String)
    var available := true
    func can_interact() -> bool: return available

class Disposable extends StaticBody3D:
    var available := true
    func can_interact() -> bool: return available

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
    camera.position = Vector3(0, 1.6, 2)
    camera.make_current()
    var usb := Collectible.new()
    var equipment := Disposable.new()
    view.add_child(usb)
    view.add_child(equipment)
    equipment.position = Vector3(1, 0, 0)
    var first := Marker.new()
    var second := Marker.new()
    usb.add_child(first)
    equipment.add_child(second)
    first.configure(usb)
    second.configure(equipment)
    await process_frame
    if not check(first.visible and second.visible, "two nearby collectibles show brackets"): return
    if not check(first.texture == second.texture, "one shared texture for all equipment"): return
    camera.position = Vector3(0, 0, 10)
    first._refresh()
    second._refresh()
    if not check(not first.visible and not second.visible and first.pulse == null and second.pulse == null, "distant markers stop both tweens"): return
    camera.position = Vector3(0, 1.6, 2)
    first._refresh()
    second._refresh()
    usb.collected.emit("usb-001")
    if not check(not first.visible and first.poll.is_stopped() and second.visible, "collecting USB hides only its own marker"): return
    await process_frame
    if not check(not is_instance_valid(first), "USB marker freed"): return
    equipment.available = false
    second._refresh()
    if not check(not second.visible and second.pulse == null, "no-signal equipment availability hides marker"): return
    equipment.queue_free()
    await process_frame
    await process_frame
    if not check(not is_instance_valid(second), "equipment removal frees marker"): return
    view.free()
    print("ALL_COLLECTIBLE_BRACKETS_OK")
    quit()
