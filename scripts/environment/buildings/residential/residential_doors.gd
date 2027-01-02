extends RefCounted

enum Style {
	TRADITIONAL,
	METAL_CLOSED,
	METAL_GRILLE,
	CONTEMPORARY
}

var city: Node3D
var rng := RandomNumberGenerator.new()
var assignments: Dictionary = {}
var counts: Array[int] = [0, 0, 0, 0]

var wood_transforms: Array[Transform3D] = []
var wood_colors: Array[Color] = []
var metal_transforms: Array[Transform3D] = []
var metal_colors: Array[Color] = []


func _init(city_node: Node3D, seed_value: int) -> void:
	city = city_node
	rng.seed = seed_value + 61983


func assign_houses(candidates: Array[Vector3]) -> void:
	var positions: Array[Vector3] = candidates.duplicate()

	for i in range(positions.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temporary := positions[i]
		positions[i] = positions[j]
		positions[j] = temporary

	var total := positions.size()
	var traditional := roundi(total * 0.40)
	var closed := roundi(total * 0.30)
	var grille := roundi(total * 0.20)

	for i in range(total):
		var style := Style.CONTEMPORARY

		if i < traditional:
			style = Style.TRADITIONAL
		elif i < traditional + closed:
			style = Style.METAL_CLOSED
		elif i < traditional + closed + grille:
			style = Style.METAL_GRILLE

		assignments[positions[i]] = style


func generate(
	house_origin: Vector3,
	base: Vector3,
	size_value: Vector3
) -> void:
	var style: int = assignments.get(
		house_origin, Style.TRADITIONAL
	)

	counts[style] += 1

	var origin := base + Vector3(
		0, 1.3, -size_value.z * 0.5
	)

	var marker := Vector2(65.506, -10.295)
	var door_point := Vector2(origin.x, origin.z)
	if door_point.distance_to(marker) < 2.0:
		print("[LorenaHomeAudit] HOUSE_ORIGIN=", house_origin)
		print("[LorenaHomeAudit] BASE=", base)
		print("[LorenaHomeAudit] SIZE=", size_value)
		print("[LorenaHomeAudit] DOOR_CENTER=", origin)
		print("[LorenaHomeAudit] STYLE=", style)
		print("[LorenaHomeAudit] DISTANCE=", door_point.distance_to(marker))

	var frame := Color("#494744")

	if style == Style.METAL_CLOSED or style == Style.METAL_GRILLE:
		frame = Color("#51565a")

	for x in [-0.61, 0.61]:
		part(
			origin, Vector3(x, 0, -0.045),
			Vector3(0.09, 2.26, 0.09), frame
		)

	part(
		origin, Vector3(0, 1.10, -0.045),
		Vector3(1.31, 0.09, 0.09), frame
	)

	var is_lorena_home := house_origin.distance_to(
		Vector3(65.5, 0.0, -6.5)
	) < 0.05

	var first_box: int = city.box_transforms.size()
	var first_wood := wood_transforms.size()
	var first_metal := metal_transforms.size()

	match style:
		Style.TRADITIONAL:
			create_traditional(origin)
		Style.METAL_CLOSED:
			create_closed_gate(origin)
		Style.METAL_GRILLE:
			create_grille_gate(origin)
		Style.CONTEMPORARY:
			create_contemporary(origin)

	create_handle(origin, style == Style.CONTEMPORARY)

	if is_lorena_home:
		city.box_transforms.resize(first_box)
		city.box_colors.resize(first_box)

		wood_transforms.resize(first_wood)
		wood_colors.resize(first_wood)

		metal_transforms.resize(first_metal)
		metal_colors.resize(first_metal)

		var door := preload(
			"res://scripts/environment/buildings/residential/npc_home_door.gd"
		).new()

		door.name = "LorenaHomeDoor"
		door.position = origin + Vector3(-0.56, 0, -0.035)

		city.add_child(door)

		print("[LorenaHome] Dynamic door installed.")



func create_traditional(origin: Vector3) -> void:
	var color := Color("#b49a80").darkened(
		rng.randf_range(0.0, 0.25)
	)

	textured_part(
		origin, Vector3(0, 0, -0.035),
		Vector3(1.12, 2.12, 0.07), color, true
	)

	for y in [-0.52, 0.52]:
		textured_part(
			origin, Vector3(0, y, -0.085),
			Vector3(0.84, 0.86, 0.025),
			color.darkened(0.12), true
		)


func create_closed_gate(origin: Vector3) -> void:
	var palette: Array[Color] = [
		Color("#777d80"),
		Color("#4b5156"),
		Color("#b2b4b1"),
		Color("#65594f")
	]

	var color := palette[
		rng.randi_range(0, palette.size() - 1)
	]

	textured_part(
		origin, Vector3(0, 0, -0.035),
		Vector3(1.12, 2.12, 0.07), color, false
	)

	for i in range(7):
		part(
			origin,
			Vector3(0, -0.90 + float(i) * 0.30, -0.085),
			Vector3(1.10, 0.035, 0.035),
			color.darkened(0.20)
		)


func create_grille_gate(origin: Vector3) -> void:
	var color := Color("#53595d").darkened(
		rng.randf_range(0.0, 0.25)
	)

	part(
		origin, Vector3(0, 0, -0.012),
		Vector3(1.12, 2.12, 0.024),
		Color("#202326")
	)

	textured_part(
		origin, Vector3(0, -0.72, -0.055),
		Vector3(1.12, 0.68, 0.07), color, false
	)

	for i in range(8):
		part(
			origin,
			Vector3(-0.49 + float(i) * 0.14, 0.34, -0.075),
			Vector3(0.035, 1.44, 0.045), color
		)

	for y in [-0.36, 0.35, 1.06]:
		part(
			origin, Vector3(0, y, -0.075),
			Vector3(1.12, 0.045, 0.045), color
		)


func create_contemporary(origin: Vector3) -> void:
	var color := Color("#c3a486").darkened(
		rng.randf_range(0.0, 0.15)
	)

	textured_part(
		origin, Vector3(0, 0, -0.035),
		Vector3(1.12, 2.12, 0.07), color, true
	)

	for i in range(8):
		part(
			origin,
			Vector3(-0.49 + float(i) * 0.14, 0, -0.085),
			Vector3(0.018, 2.08, 0.018),
			color.darkened(0.38)
		)


func create_handle(origin: Vector3, vertical: bool) -> void:
	part(
		origin, Vector3(0.43, -0.10, -0.105),
		Vector3(0.07, 0.18, 0.025),
		Color("#35393c")
	)

	var handle_size := Vector3(0.14, 0.035, 0.045)

	if vertical:
		handle_size = Vector3(0.035, 0.45, 0.055)

	part(
		origin, Vector3(0.39, -0.06, -0.145),
		handle_size, Color("#777d80")
	)

	part(
		origin, Vector3(0.43, -0.16, -0.125),
		Vector3(0.025, 0.025, 0.012),
		Color("#414548")
	)


func part(
	origin: Vector3,
	offset: Vector3,
	size_value: Vector3,
	color: Color
) -> void:
	city.box_transforms.append(
		Transform3D(
			Basis.IDENTITY.scaled(size_value),
			origin + offset
		)
	)

	city.box_colors.append(color)


func textured_part(
	origin: Vector3,
	offset: Vector3,
	size_value: Vector3,
	color: Color,
	wood: bool
) -> void:
	var transform_value := Transform3D(
		Basis.IDENTITY.scaled(size_value),
		origin + offset
	)

	if wood:
		wood_transforms.append(transform_value)
		wood_colors.append(color)
	else:
		metal_transforms.append(transform_value)
		metal_colors.append(color)


func create_batches() -> void:
	var wood := preload(
		"res://assets/materials/environment/door_wood.tres"
	).duplicate() as StandardMaterial3D

	wood.normal_enabled = false
	wood.normal_texture = null
	wood.vertex_color_use_as_albedo = true
	wood.texture_filter = 3

	var metal := preload(
		"res://assets/materials/environment/industrial_gate.tres"
	).duplicate() as StandardMaterial3D

	metal.uv1_scale = Vector3.ONE

	create_batch(
		"ResidentialWoodDoorBatch",
		wood_transforms, wood_colors, wood
	)

	create_batch(
		"ResidentialMetalDoorBatch",
		metal_transforms, metal_colors, metal
	)

	print(
		"[ResidentialDoors] Traditional: ", counts[0],
		" | Metal closed: ", counts[1],
		" | Metal grille: ", counts[2],
		" | Contemporary: ", counts[3]
	)


func create_batch(
	batch_name: String,
	transforms: Array[Transform3D],
	colors: Array[Color],
	material: Material
) -> void:
	if transforms.is_empty():
		return

	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material

	if city.spatial_batching_enabled and city.streaming_chunk_config != null and city.streaming_chunk_config.is_valid():
		var count: int = city.spatial_batcher.create_world_batches(
			city,
			batch_name,
			mesh,
			transforms,
			colors,
			city.streaming_chunk_config
		)

		assert(count == transforms.size())
		return

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()

	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, colors[i])

	var visual := MultiMeshInstance3D.new()
	visual.name = batch_name
	visual.multimesh = batch
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	city.add_child(visual)
