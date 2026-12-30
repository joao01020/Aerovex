extends SceneTree
const Spawn = preload("res://scripts/npcs/isabela_dancer_spawn.gd")
const CLIP := &"Isabela_Dance_40s"
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func run() -> void:
	var world := Node3D.new()
	world.name = "TestWorld"
	root.add_child(world)
	current_scene = world
	var lounge := Node3D.new()
	lounge.name = "Lounge"
	lounge.position = Vector3(7, 0, 2)
	world.add_child(lounge)
	check(Spawn.spawn(lounge) == null, "no spawn in geometry-only world")
	var player := Node3D.new()
	player.name = "Player"
	world.add_child(player)
	player.global_position = Spawn.SPAWN_POSITION + Vector3(0, 0, 3)
	for old_name in ["Isabela", "Andre", "Vinicius"]:
		var old := Node3D.new()
		old.name = old_name
		lounge.add_child(old)
	var npc := Spawn.spawn(lounge)
	check(npc != null, "NPC instantiated")
	if npc == null:
		world.queue_free()
		await process_frame
		quit(1)
		return
	check(Spawn.spawn(lounge) == npc and get_nodes_in_group("isabela_dancer").size() == 1, "idempotent spawn")
	check(npc.global_position.is_equal_approx(Spawn.SPAWN_POSITION), "world coordinates")
	var direction := Spawn.DJ_POSITION - npc.global_position
	direction.y = 0.0
	check(npc.global_basis.z.normalized().dot(direction.normalized()) > 0.9999, "faces DJ")
	check(npc.global_basis.y.normalized().dot(Vector3.UP) > 0.9999, "upright")
	check(lounge.has_node("Isabela") and lounge.has_node("Andre") and lounge.has_node("Vinicius"), "existing NPCs preserved")
	var body := npc.get_node_or_null("NpcCollision") as StaticBody3D
	var collider := npc.get_node_or_null("NpcCollision/Capsule") as CollisionShape3D
	check(body != null and body.collision_layer == 1 and collider != null and collider.shape is CapsuleShape3D, "solid capsule")
	await physics_frame
	await physics_frame
	var center := npc.global_position + Vector3.UP * 0.8
	var ray := PhysicsRayQueryParameters3D.create(center + Vector3(0, 0, 2), center - Vector3(0, 0, 2), 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(hit.get("collider") == body, "physics ray hits actual collider")
	var anim := npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var controller = npc.get_node("DanceController")
	check(anim.has_animation(CLIP) and absf(anim.get_animation(CLIP).length - 40.0) < 0.15, "40-second animation")
	check(anim.get_animation(CLIP).loop_mode == Animation.LOOP_LINEAR and anim.is_playing(), "loop playing")
	var all_off := true
	for mesh in npc.find_children("*", "GeometryInstance3D", true, false):
		all_off = all_off and (mesh as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(all_off, "individual shadows disabled")
	check(is_equal_approx(controller.sensor_timer.wait_time, 0.2), "200 ms timer")
	anim.seek(12.0, true)
	player.global_position = npc.global_position + Vector3(56, 0, 0)
	await create_timer(0.26).timeout
	check(controller.sleeping and not anim.is_playing(), "pause above 55m")
	var paused := anim.current_animation_position
	await create_timer(0.25).timeout
	check(absf(anim.current_animation_position - paused) < 0.01, "phase frozen")
	player.global_position = npc.global_position + Vector3(50, 0, 0)
	controller.evaluate_distance()
	check(controller.sleeping, "hysteresis at 50m")
	player.global_position = npc.global_position + Vector3(44, 0, 0)
	controller.evaluate_distance()
	check(not controller.sleeping and anim.is_playing(), "wake below 45m")
	check(absf(anim.current_animation_position - paused) < 0.05, "resume without restart")
	player.global_position = npc.global_position + Vector3(56, 0, 0)
	controller.evaluate_distance()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.global_position = npc.global_position + Vector3(0, 2, 10)
	camera.make_current()
	controller.evaluate_distance()
	check(not controller.sleeping, "nearby FPV camera keeps dance active")
	camera.queue_free()
	world.queue_free()
	await process_frame
	print("RESULT: ", checks - failures, " PASS, ", failures, " FAIL")
	quit(0 if failures == 0 else 1)
