extends SceneTree
const AndreSpawn = preload("res://scripts/npcs/andre_spawn.gd")
const VinSpawn = preload("res://scripts/npcs/vinicius_spawn.gd")
const Pair = preload("res://scripts/npcs/vinicius_pair.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var lounge := Node3D.new()
	lounge.name = "NightclubOutdoorLounge"
	world.add_child(lounge)
	assert(VinSpawn.spawn(lounge) == null)
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0,0,0)
	world.add_child(player)
	var drone := RigidBody3D.new()
	drone.name = "Drone"
	drone.freeze = true
	drone.position = Vector3(0,3,0)
	world.add_child(drone)
	var andre := AndreSpawn.spawn(lounge)
	assert(andre != null)
	var vin := VinSpawn.spawn(lounge)
	assert(vin != null and VinSpawn.spawn(lounge) == vin)
	var pair = vin.get_node("ConversationPair")
	assert(pair != null)
	assert(vin.global_position.distance_to(andre.global_position) > 1.4)
	assert(vin.global_basis.z.dot((andre.global_position-vin.global_position).normalized()) > 0.99)
	assert(vin.get_node("NpcCollision") is StaticBody3D)
	assert(andre.get_node("NpcCollision") is StaticBody3D)
	assert(pair.andre_controller.sensor_timer.is_stopped())
	await physics_frame
	await physics_frame
	var q := PhysicsRayQueryParameters3D.create(vin.global_position + Vector3(0,0.9,-0.8), vin.global_position + Vector3(0,0.9,0.8), 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	assert(hit.get("collider") == vin.get_node("NpcCollision"))
	print("PASS: placement, capsule physics and no duplicate")
	await create_timer(0.5).timeout
	assert(pair.state == Pair.State.CONVERSATION)
	assert(absf(pair.andre_anim.current_animation_position-pair.vin_anim.current_animation_position) < 0.11)
	var phase: float = pair.andre_anim.current_animation_position
	player.global_position = vin.global_position + Vector3(0,0,1.5)
	await create_timer(0.5).timeout
	assert(pair.state == Pair.State.PLAYER)
	assert(pair.vin_anim.current_animation == pair.attention_clip)
	assert(absf(pair.phase-phase) < 0.6)
	assert(pair.vin_head.active)
	player.global_position = Vector3.ZERO
	await create_timer(1.0).timeout
	assert(pair.state == Pair.State.PLAYER)
	await create_timer(1.4).timeout
	assert(pair.state == Pair.State.CONVERSATION)
	assert(absf(pair.andre_anim.current_animation_position-pair.vin_anim.current_animation_position) < 0.11)
	assert(pair.andre_anim.current_animation_position > phase)
	print("PASS: synchronized pause, attention, 2-second return")
	drone.global_position = andre.global_position + andre.global_basis.z * 6.0 + Vector3.UP * 3.0
	await create_timer(0.5).timeout
	assert(pair.state == Pair.State.DRONE_POINT)
	assert(pair.vin_anim.current_animation == Pair.LOOK)
	await create_timer(3.8).timeout
	assert(pair.state == Pair.State.DRONE_WATCH)
	drone.global_position = Vector3.ZERO
	await create_timer(2.4).timeout
	assert(pair.state == Pair.State.CONVERSATION)
	print("PASS: drone point, looks, watches, resumes")
	player.global_position = Vector3(0,0,-200)
	drone.global_position = Vector3(0,0,-200)
	await create_timer(0.5).timeout
	assert(pair.sleeping and not pair.vin_anim.is_playing() and not pair.andre_anim.is_playing())
	player.global_position = Vector3.ZERO
	await create_timer(0.5).timeout
	assert(not pair.sleeping and pair.vin_anim.is_playing() and pair.andre_anim.is_playing())
	assert(absf(pair.andre_anim.current_animation_position-pair.vin_anim.current_animation_position) < 0.11)
	print("PASS: distance sleep and synchronized wake")
	world.queue_free()
	await process_frame
	quit()
