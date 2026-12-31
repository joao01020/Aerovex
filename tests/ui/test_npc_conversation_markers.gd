extends SceneTree
const Bubble = preload("res://scripts/ui/npc_conversation_marker.gd")
const Point = preload("res://scripts/ui/interaction_point.gd")

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, label: String) -> bool:
    if not ok:
        printerr("FAIL: ", label)
        quit(1)
        return false
    print("PASS: ", label)
    return true

func make_actor(view: Node, actor_name: String, pos: Vector3) -> Node3D:
    var actor := Node3D.new()
    actor.name = actor_name
    view.add_child(actor)
    actor.position = pos
    var sk := Skeleton3D.new()
    sk.name = "Skeleton3D"
    actor.add_child(sk)
    sk.add_bone("head")
    sk.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3.UP))
    sk.set_bone_pose_position(0, Vector3.UP)
    return actor

func attach(actor: Node3D) -> Bubble:
    var bubble := Bubble.new()
    bubble.name = "ConversationBubble"
    actor.add_child(bubble)
    if not bubble.configure_npc(actor):
        return null
    return bubble

func _run() -> void:
    var view := SubViewport.new()
    view.size = Vector2i(1280, 720)
    root.add_child(view)
    var camera := Camera3D.new()
    camera.name = "PlayerCamera"
    view.add_child(camera)
    camera.make_current()
    var caio := make_actor(view, "Caio", Vector3(5, 0, 8))
    var camila := make_actor(view, "Camila", Vector3(-20, 0, -20))
    var other := make_actor(view, "OtherNPC", caio.position)
    var manager := Point.PointManager.new()
    view.add_child(manager)
    camera.position = caio.position + Vector3(0, 1.5, 2)
    var a := attach(caio)
    var b := attach(camila)
    if not check(is_instance_valid(a) and is_instance_valid(b), "two explicit NPC attachments"): return
    if not check(not other.has_node("ConversationBubble"), "nearby unrelated NPC untouched"): return
    if not check(get_nodes_in_group(Point.MANAGER_GROUP).size() == 1 and manager.markers.size() == 2, "existing manager reused"): return
    if not check(a.poll == null and b.poll == null and a.texture == b.texture, "one shared atlas, no per-NPC timer"): return
    if not check(a.visible and not b.visible and not a.no_depth_test, "range and depth-test"): return
    var old := a.global_position
    var sk := caio.get_node("Skeleton3D") as Skeleton3D
    sk.set_bone_pose_position(0, Vector3(0, 1.3, 0))
    manager._tick()
    if not check(a.global_position.y > old.y + 0.25, "follows animated head"): return
    caio.position += Vector3(1, 0, 0)
    manager._tick()
    if not check(absf(a.global_position.x - caio.global_position.x) < 0.01, "follows moved NPC without coordinates"): return
    a.set_conversation_active(true)
    manager._tick()
    if not check(not a.visible, "conversation hides marker"): return
    a.set_conversation_active(false)
    manager._tick()
    if not check(a.visible, "marker returns"): return
    camera.position = camila.position + Vector3(0, 1.5, 2)
    manager._tick()
    if not check(b.visible and not a.visible, "Camila marker when nearby"): return
    b.set_conversation_available(false)
    manager._tick()
    if not check(not b.visible, "unavailable NPC hidden"): return
    b.set_conversation_available(true)
    b._refresh_point(camera, true)
    if not check(not b.visible, "blocked UI hides marker"): return
    camera.name = "DroneCamera"
    manager._tick()
    if not check(not b.visible, "drone mode hides marker"): return
    var a_ref: WeakRef = weakref(a)
    var b_ref: WeakRef = weakref(b)
    caio.queue_free()
    await process_frame
    if not check(a_ref.get_ref() == null and manager.markers.size() == 1, "NPC despawn releases marker registration"): return
    camila.queue_free()
    await process_frame
    if not check(b_ref.get_ref() == null and manager.markers.is_empty() and manager.timer.is_stopped(), "last NPC despawn stops unused manager timer"): return
    a_ref = null
    b_ref = null
    view.queue_free()
    await process_frame
    await process_frame
    print("NPC_NAMED_CONVERSATION_MARKERS_OK")
    quit()
