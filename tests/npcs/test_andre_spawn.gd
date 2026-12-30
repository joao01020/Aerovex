extends SceneTree
const Spawn = preload("res://scripts/npcs/andre_spawn.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	world.name = "TestWorld"
	root.add_child(world)
	current_scene = world
	var lounge := Node3D.new()
	lounge.position = Vector3(0.0, 0.21, 41.9)
	lounge.name = "NightclubOutdoorLounge"
	world.add_child(lounge)
	assert(Spawn.spawn(lounge) == null, "geometry-only scene must not spawn NPC")
	print("PASS: no spawn without actors")

	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3(0, 0.2, 0)
	world.add_child(player)
	var drone := Node3D.new()
	drone.name = "Drone"
	drone.position = Vector3(0, 3, 0)
	world.add_child(drone)

	var npc := Spawn.spawn(lounge)
	assert(npc != null)
	assert(npc.global_position.distance_to(Vector3(1.730, 0.200, 44.088)) < 0.001)
	assert(Spawn.spawn(lounge) == npc)
	assert(npc.get_node("NpcCollision") is StaticBody3D)
	print("PASS: exact global position, collider, no duplicate")
	var controller = npc.get_node("AndreReactions")
	assert(controller.animation_player.current_animation == controller.CONVERSATION)
	# Approach from the NPC's own front, regardless of chosen rotation.
	var forward := npc.global_basis.z.normalized()
	player.global_position = npc.global_position + forward * 2.0
	await create_timer(0.8).timeout
	assert(controller.state == controller.State.PLAYER_ATTENTION)
	player.global_position = Vector3.ZERO
	drone.global_position = npc.global_position + forward * 5.0 + Vector3.UP * 3.0
	await create_timer(0.8).timeout
	assert(controller.state == controller.State.DRONE_POINT)
	drone.global_position = Vector3.ZERO
	await create_timer(0.8).timeout
	assert(controller.state == controller.State.CONVERSATION)
	print("PASS: player attention, drone point, conversation restored")
	world.queue_free()
	await process_frame
	print("PASS: integration fixture")
	quit()
