extends RefCounted
const Pair = preload("res://scripts/npcs/vinicius_pair.gd")
const MODEL := "res://assets/models/npcs/vinicius/npc_vinicius.glb"
const DISTANCE := 1.50
const SIDE_OFFSET := 0.20

static func spawn(lounge: Node3D) -> Node3D:
	if not is_instance_valid(lounge) or not lounge.is_inside_tree():
		return null
	var existing := lounge.get_node_or_null("Vinicius") as Node3D
	if existing != null:
		return existing
	var andre := lounge.get_node_or_null("Andre") as Node3D
	if andre == null:
		return null
	var control := andre.get_node_or_null("AndreReactions")
	if control == null or not ResourceLoader.exists(MODEL):
		push_warning("[Vinicius] Andre controller or imported model unavailable.")
		return null
	var packed := load(MODEL) as PackedScene
	if packed == null:
		return null
	var npc := packed.instantiate() as Node3D
	if npc == null:
		return null
	npc.name = "Vinicius"
	lounge.add_child(npc)
	var forward := andre.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := Vector3.UP.cross(forward)
	npc.global_position = andre.global_position + forward * DISTANCE + right * SIDE_OFFSET
	var facing := andre.global_position - npc.global_position
	npc.global_rotation = Vector3(0.0, atan2(facing.x, facing.z), 0.0)
	var pair := Pair.new()
	pair.name = "ConversationPair"
	if not pair.configure(andre, npc, control):
		pair.free()
		npc.queue_free()
		push_warning("[Vinicius] Incompatible Andre integration or animation clips.")
		return null
	add_collision(npc, 1.83)
	# Existing Andre collider stays intact.
	if andre.find_children("*", "StaticBody3D", true, false).is_empty():
		add_collision(andre, 1.75)
	npc.add_child(pair)
	print("[Vinicius] Outdoor pair ready: ", npc.global_position)
	return npc

static func add_collision(npc: Node3D, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "NpcCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = height
	collider.shape = capsule
	collider.position.y = height * 0.5
	body.add_child(collider)
	npc.add_child(body)
