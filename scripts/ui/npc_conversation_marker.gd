extends "res://scripts/ui/interaction_point.gd"
## Registered only by explicitly selected NPC scripts.
const TALK_DISTANCE := 4.0
const BUBBLE_CACHE := &"npc_conversation_bubble_atlas"
var skeleton: Skeleton3D
var head_index := -1
var conversation_available := true
var conversation_active := false
var point_manager: Node

func configure_npc(target: Node3D) -> bool:
    pickup = target
    hide()
    # Local model lookup, once. Never scan the rest of the world.
    for node in target.find_children("*", "Skeleton3D", true, false):
        var sk := node as Skeleton3D
        var index := _find_head(sk)
        if index >= 0:
            skeleton = sk
            head_index = index
            break
    if not is_instance_valid(skeleton):
        push_warning("[NPC Conversation] Head bone not found: " + str(target.get_path()))
        queue_free()
        return false
    top_level = true
    pixel_size = 0.0035
    billboard = BaseMaterial3D.BILLBOARD_ENABLED
    shaded = false
    no_depth_test = false
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    point_manager = get_tree().get_first_node_in_group(MANAGER_GROUP)
    if not is_instance_valid(point_manager):
        point_manager = PointManager.new()
        point_manager.name = "InteractionPointManager"
        var owner_scene := get_tree().current_scene
        if not is_instance_valid(owner_scene) or owner_scene.get_viewport() != get_viewport():
            owner_scene = get_viewport()
        owner_scene.add_child(point_manager)
    # Retain the atlas for this scene only, not in static script state.
    if not point_manager.has_meta(BUBBLE_CACHE):
        point_manager.set_meta(BUBBLE_CACHE, _make_bubble_texture())
    texture = point_manager.get_meta(BUBBLE_CACHE) as Texture2D
    hframes = 4
    point_manager.call("register", self)
    print("[NPC Conversation] Bubble attached to ", target.name)
    return true

func _find_head(sk: Skeleton3D) -> int:
    for i in range(sk.get_bone_count()):
        var n := String(sk.get_bone_name(i)).to_lower().replace(" ", "").replace("_", "").replace(":", "").replace(".", "")
        if n == "head" or n == "mixamorighead" or n.ends_with("bip01head") or n.ends_with("biphead") or n.ends_with("head"):
            return i
    return -1

func set_conversation_available(value: bool) -> void:
    conversation_available = value
    if not value:
        _deactivate()

func set_conversation_active(value: bool) -> void:
    conversation_active = value
    if value:
        _deactivate()

func _refresh_point(camera: Camera3D, blocked: bool) -> void:
    if not is_instance_valid(pickup) or not is_instance_valid(skeleton) or pickup.is_queued_for_deletion():
        _on_collected()
        return
    if blocked or not conversation_available or conversation_active or not is_instance_valid(camera) or camera.name != "PlayerCamera" or not pickup.is_visible_in_tree():
        _deactivate()
        return
    # Cheap range rejection before querying the animated skeleton.
    if camera.global_position.distance_squared_to(pickup.global_position) > 36.0:
        _deactivate()
        return
    var anchor := skeleton.to_global(skeleton.get_bone_global_pose(head_index).origin) + Vector3.UP * 0.28
    if camera.global_position.distance_squared_to(anchor) > TALK_DISTANCE * TALK_DISTANCE:
        _deactivate()
        return
    global_position = anchor
    frame = int(Time.get_ticks_msec() / 400.0) % 4
    show()

func _exit_tree() -> void:
    # Explicitly release the manager registration on despawn / scene exit.
    if is_instance_valid(point_manager) and not point_manager.is_queued_for_deletion():
        point_manager.markers.erase(self)
        if point_manager.markers.is_empty() and is_instance_valid(point_manager.timer):
            point_manager.timer.stop()
    point_manager = null
    skeleton = null
    pickup = null
    texture = null

func _make_bubble_texture() -> Texture2D:
    var image := Image.create_empty(TEXTURE_SIZE * 4, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
    var amber := Color("#ffcc79")
    var dots := [Vector2(34, 42), Vector2(48, 42), Vector2(62, 42)]
    for phase in range(4):
        for y in range(TEXTURE_SIZE):
            for x in range(TEXTURE_SIZE):
                var p := Vector2(x, y)
                var q := (p - Vector2(48, 42)).abs() - Vector2(23, 13)
                var sd := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 8.0
                var d := absf(sd)
                if p.x > 34.0 and p.x < 48.0 and p.y > 58.0:
                    d = 100.0
                d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(34, 63), Vector2(34, 75))))
                d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(34, 75), Vector2(48, 63))))
                var core := 1.0 - smoothstep(1.2, 2.3, d)
                var halo := 0.26 * (1.0 - smoothstep(1.5, 7.0, d))
                var alpha := maxf(core, halo)
                for j in range(dots.size()):
                    var dot_distance := p.distance_to(dots[j])
                    var strength := 1.0 if phase == j or phase == 3 else 0.48
                    alpha = maxf(alpha, strength * (1.0 - smoothstep(2.5, 4.2, dot_distance)))
                image.set_pixel(x + phase * TEXTURE_SIZE, y, Color(amber.r, amber.g, amber.b, alpha))
    return ImageTexture.create_from_image(image)
