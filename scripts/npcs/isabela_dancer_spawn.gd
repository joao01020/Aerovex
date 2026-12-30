extends RefCounted
const Dancer = preload("res://scripts/npcs/isabela_dancer.gd")
const MODEL := "res://assets/models/npcs/isabela_dancer/npc_isabela_dancer.glb"
const SPAWN_POSITION := Vector3(-1.494, 0.224, 30.175)
const DJ_POSITION := Vector3(2.794, 0.439, 31.431)
const HEIGHT := 1.67
const RADIUS := 0.28

static func spawn(lounge: Node3D) -> Node3D:
	if not is_instance_valid(lounge) or not lounge.is_inside_tree():
		return null
	var existing := lounge.get_node_or_null("IsabelaDancer") as Node3D
	if existing != null:
		return existing
	var world: Node = lounge.get_tree().current_scene
	if world == null:
		world = lounge.get_tree().root
	var player := world.find_child("Player", true, false) as Node3D
	# Geometry-only tests do not create a player; skip asset loading there.
	if player == null:
		return null
	if not ResourceLoader.exists(MODEL):
		push_warning("[IsabelaDancer] Model not imported.")
		return null
	var packed := load(MODEL) as PackedScene
	if packed == null:
		return null
	var npc := packed.instantiate() as Node3D
	if npc == null:
		return null
	var anim := npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null or not anim.has_animation(Dancer.CLIP):
		npc.free()
		push_warning("[IsabelaDancer] Missing dance animation.")
		return null
	if absf(anim.get_animation(Dancer.CLIP).length - 40.0) > 0.15:
		npc.free()
		push_warning("[IsabelaDancer] Unexpected dance duration.")
		return null
	npc.name = "IsabelaDancer"
	npc.add_to_group("isabela_dancer")
	for mesh in npc.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lounge.add_child(npc)
	# Markers are world coordinates, including the ground elevation.
	npc.global_position = SPAWN_POSITION
	var target := DJ_POSITION
	target.y = SPAWN_POSITION.y
	# Blender front -Y becomes +Z in the exported Godot model.
	npc.look_at(target, Vector3.UP, true)
	add_collision(npc)
	var controller := Dancer.new()
	controller.name = "DanceController"
	controller.configure(npc, player, anim)
	npc.add_child(controller)
	print("[IsabelaDancer] Ready: ", npc.global_position)
	return npc

static func add_collision(npc: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "NpcCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var collider := CollisionShape3D.new()
	collider.name = "Capsule"
	collider.shape = shape
	collider.position.y = HEIGHT * 0.5
	body.add_child(collider)
	npc.add_child(body)
