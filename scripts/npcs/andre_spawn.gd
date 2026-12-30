extends RefCounted
## Permanent outdoor NPC, created only after the lounge is added to the world.

const Reactions = preload("res://scripts/npcs/andre_reactions.gd")
const MODEL_PATH := "res://assets/models/npcs/andre/npc_andre.glb"
const SPAWN_POSITION := Vector3(1.730, 0.200, 44.088)
# +Z is the model's front; initial heading toward the lounge center.
const SPAWN_YAW_DEGREES := -142.0

static func spawn(lounge: Node3D) -> Node3D:
	if not is_instance_valid(lounge) or not lounge.is_inside_tree():
		return null
	var existing := lounge.get_node_or_null("Andre") as Node3D
	if existing != null:
		return existing

	var tree := lounge.get_tree()
	var world: Node = tree.current_scene
	if world == null:
		world = tree.root
	var player := world.find_child("Player", true, false) as Node3D
	var drone := world.find_child("Drone", true, false) as Node3D
	# Geometry-only/headless tests may create the lounge without the actors.
	# No model load, polling, or errors in those scenes.
	if player == null or drone == null:
		return null
	if not ResourceLoader.exists(MODEL_PATH):
		push_warning("[Andre] Model unavailable; import the GLB first.")
		return null
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("[Andre] Model could not be loaded.")
		return null
	var npc := scene.instantiate() as Node3D
	if npc == null:
		return null
	npc.name = "Andre"
	lounge.add_child(npc)
	npc.global_position = SPAWN_POSITION
	npc.global_rotation = Vector3(0.0, deg_to_rad(SPAWN_YAW_DEGREES), 0.0)

	# Use the actual player's camera rather than the currently active FPV camera.
	var cameras := player.find_children("*", "Camera3D", true, false)
	var eye: Node3D
	if not cameras.is_empty():
		eye = cameras[0] as Node3D
	else:
		var anchor := Marker3D.new()
		anchor.name = "AndreEyeTarget"
		anchor.position = Vector3(0.0, 1.55, 0.0)
		player.add_child(anchor)
		npc.tree_exiting.connect(anchor.queue_free)
		eye = anchor

	var body := StaticBody3D.new()
	body.name = "NpcCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.75
	collider.shape = capsule
	collider.position.y = 0.875
	body.add_child(collider)
	npc.add_child(body)

	var controller := Reactions.new()
	controller.name = "AndreReactions"
	controller.configure(eye, drone)
	npc.add_child(controller)
	print("[Andre] Outdoor NPC placed at: ", npc.global_position)
	return npc
