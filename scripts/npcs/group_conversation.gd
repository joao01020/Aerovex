extends Node
## Runs from the existing pair sensor; no additional timer or _process.
const Mouth = preload("res://scripts/npcs/pulse_mouth.gd")
const BLEND := 0.40
const NEAR := 24.0
const FAR := 30.0

var pair: Node
var actors: Array[Node3D] = []
var anchors: Array[Node3D] = []
var mouths: Dictionary = {}
var isa_look: LookAtModifier3D
var isa_tween: Tween
var rng := RandomNumberGenerator.new()
var ready_group := false
var retry := 0.0
var attempts := 0
var awake := false
var reacting := false
var speaker := -1
var last_speaker := -1
var turn_bag: Array[int] = []
var turn_left := 0.0
var gaze_left := 0.0
var drink_left := 0.0
var laugh_left := 0.0
var gaze_cache: Dictionary = {}

func configure(owner_pair: Node) -> void:
	pair = owner_pair
	rng.randomize()

func find_bone(sk: Skeleton3D, wanted: String) -> int:
	for i in sk.get_bone_count():
		var n := String(sk.get_bone_name(i)).to_lower()
		if n == wanted or n.ends_with(":" + wanted) or n.ends_with("_" + wanted):
			return i
	return -1

func setup_group() -> bool:
	var world := get_tree().root
	var caio: Node3D
	var isabela: Node3D
	for node in world.find_children("Caio", "Node3D", true, false):
		if node.has_method("enable_group_conversation"):
			caio = node as Node3D
			break
	for node in world.find_children("Isabela", "Node3D", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("/isabela_idle.gd"):
			isabela = node as Node3D
			break
	var andre := pair.get("andre") as Node3D
	var vin := pair.get("vinicius") as Node3D
	if not is_instance_valid(caio) or not is_instance_valid(isabela) or not is_instance_valid(andre) or not is_instance_valid(vin):
		return false
	if not caio.has_method("enable_group_conversation") or caio.get("_attention") == null:
		return false
	actors = [andre, vin, caio, isabela]
	for i in actors.size():
		var npc := actors[i]
		var sk := npc.find_children("*", "Skeleton3D", true, false)
		var anchor := Marker3D.new()
		anchor.name = "PulseConversationEyes"
		npc.add_child(anchor)
		anchor.position.y = 1.55
		anchors.append(anchor)
		if sk.is_empty():
			continue
		var skeleton := sk[0] as Skeleton3D
		var head := find_bone(skeleton, "head")
		if head >= 0:
			var eye := skeleton.to_global(skeleton.get_bone_global_pose(head).origin)
			# Clamp to human head height; imported rest poses vary by model.
			var h := npc.to_local(eye).y
			if h > 1.25 and h < 2.0:
				anchor.position.y = h + 0.06
		if i == 2:
			continue # Caio already has a face modifier.
		var jaw := find_bone(skeleton, "jaw")
		if jaw >= 0:
			var mouth := Mouth.new()
			mouth.name = "PulseSpeech"
			mouth.setup(skeleton, jaw)
			mouth.active = false
			skeleton.add_child(mouth)
			mouths[i] = mouth
		else:
			print("[PulseGroup] Jaw not found: ", npc.name)
		if i == 3 and head >= 0:
			isa_look = LookAtModifier3D.new()
			isa_look.name = "PulseIsabelaLook"
			isa_look.bone_name = skeleton.get_bone_name(head)
			isa_look.forward_axis = LookAtModifier3D.BONE_AXIS_PLUS_Z
			isa_look.primary_rotation_axis = Vector3.AXIS_Y
			isa_look.use_angle_limitation = true
			isa_look.primary_limit_angle = deg_to_rad(52.0)
			isa_look.secondary_limit_angle = deg_to_rad(25.0)
			isa_look.influence = 0.0
			isa_look.active = false
			skeleton.add_child(isa_look)
	caio.call("enable_group_conversation")
	drink_left = rng.randf_range(12.0, 30.0)
	laugh_left = rng.randf_range(35.0, 90.0)
	ready_group = true
	print("[PulseGroup] Ready: Andre, Vinicius, Caio, Isabela. Jaw modifiers: ", mouths.keys())
	return true

func tick(dt: float) -> void:
	if not ready_group:
		retry -= dt
		if retry <= 0.0 and attempts < 40:
			retry = 1.0
			attempts += 1
			setup_group()
		return
	for npc in actors:
		if not is_instance_valid(npc):
			return
	var camera := get_viewport().get_camera_3d()
	var limit := FAR if awake else NEAR
	var near := is_instance_valid(camera) and camera.global_position.distance_squared_to(actors[0].global_position) <= limit * limit
	var pair_sleeping := bool(pair.get("sleeping"))
	if not near or pair_sleeping:
		if awake:
			awake = false
			stop_group()
		return
	if not awake:
		awake = true
		turn_left = 0.0
		gaze_left = 0.0
		gaze_cache.clear()
	var state := int(pair.get("state"))
	if state != 0:
		if not reacting:
			reacting = true
			set_speaker(-1)
			set_mouths_active(false)
			gaze_cache.clear()
		var target := pair.get("player_target") as Node3D if state == 1 else pair.get("drone_target") as Node3D
		# Existing pair owns Andre and Vinicius during interruptions.
		set_look(2, target)
		set_look(3, target)
		return
	if reacting:
		reacting = false
		gaze_cache.clear()
		turn_left = 0.0
		gaze_left = 0.0
	set_mouths_active(true)
	turn_left -= dt
	gaze_left -= dt
	drink_left -= dt
	laugh_left -= dt
	if speaker == 2 and not bool(actors[2].call("group_can_speak")):
		turn_left = 0.0
	if turn_left <= 0.0:
		next_turn()
	if gaze_left <= 0.0:
		refresh_gazes()
	if drink_left <= 0.0 and speaker != 2:
		if bool(actors[2].call("group_drink_now")):
			drink_left = rng.randf_range(20.0, 50.0)
		else:
			drink_left = 3.0
	if laugh_left <= 0.0 and speaker != 2:
		if bool(actors[2].call("laugh_now")):
			laugh_left = rng.randf_range(35.0, 90.0)
		else:
			laugh_left = 5.0

func set_mouths_active(value: bool) -> void:
	for mouth in mouths.values():
		(mouth as SkeletonModifier3D).active = value

func set_speaker(i: int) -> void:
	if speaker == i:
		return
	speaker = i
	for j in mouths:
		mouths[j].call("set_voice", j == i)
	actors[2].call("set_speaking", i == 2)
	if i >= 0:
		last_speaker = i

func next_turn() -> void:
	if speaker >= 0 and rng.randf() < 0.28:
		set_speaker(-1)
		turn_left = rng.randf_range(1.0, 3.5)
	else:
		var eligible: Array[int] = []
		for i in actors.size():
			if i == last_speaker:
				continue
			if i == 2 and not bool(actors[2].call("group_can_speak")):
				continue
			eligible.append(i)
		var choices: Array[int] = []
		for i in eligible:
			if turn_bag.has(i):
				choices.append(i)
		if choices.is_empty():
			turn_bag = [0, 1, 2, 3]
			choices = eligible
		if choices.is_empty():
			set_speaker(-1)
			turn_left = 2.0
		else:
			var chosen := choices[rng.randi_range(0, choices.size() - 1)]
			turn_bag.erase(chosen)
			set_speaker(chosen)
			turn_left = rng.randf_range(3.0, 8.0)
	gaze_left = 0.0

func refresh_gazes() -> void:
	gaze_left = rng.randf_range(2.0, 5.0)
	for i in actors.size():
		var choices: Array[int] = []
		for j in actors.size():
			if i == j:
				continue
			var delta := anchors[j].global_position - actors[i].global_position
			delta.y = 0.0
			var front := actors[i].global_basis.z
			front.y = 0.0
			if front.normalized().dot(delta.normalized()) > 0.20:
				choices.append(j)
		if choices.is_empty() or rng.randf() < 0.12:
			set_look(i, null)
		elif choices.has(speaker) and rng.randf() < 0.82:
			set_look(i, anchors[speaker])
		else:
			set_look(i, anchors[choices[rng.randi_range(0, choices.size()-1)]])

func set_look(i: int, target: Node3D) -> void:
	if gaze_cache.has(i) and gaze_cache[i] == target:
		return
	gaze_cache[i] = target
	match i:
		0:
			var controller := pair.get("andre_controller") as Node
			controller.call("track_target", target)
		1:
			pair.call("track", target)
		2:
			actors[2].call("set_group_gaze", target)
		3:
			if not is_instance_valid(isa_look):
				return
			if isa_tween != null and isa_tween.is_valid():
				isa_tween.kill()
			if is_instance_valid(target):
				isa_look.active = true
				isa_look.target_node = isa_look.get_path_to(target)
				isa_look.duration = BLEND
				isa_tween = create_tween()
				isa_tween.tween_property(isa_look, "influence", 0.85, BLEND)
			else:
				isa_tween = create_tween()
				isa_tween.tween_property(isa_look, "influence", 0.0, BLEND)
				isa_tween.tween_callback(disable_isabela_look)

func disable_isabela_look() -> void:
	if is_instance_valid(isa_look):
		isa_look.active = false
		isa_look.target_node = NodePath("")

func stop_group() -> void:
	set_speaker(-1)
	set_mouths_active(false)
	gaze_cache.clear()
	# Do not overwrite a live player/drone reaction.
	if int(pair.get("state")) == 0 and not bool(pair.get("sleeping")):
		set_look(0, null)
		set_look(1, null)
	set_look(2, null)
	set_look(3, null)
	reacting = false
	turn_left = 0.0
