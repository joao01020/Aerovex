extends RefCounted

var power_connections: Dictionary = {}

const CHIMNEY_RATIO := 0.10

const IndustrialSmoke = preload(
    "res://scripts/environment/buildings/industrial/industrial_factory.gd"
)

var chimney_positions: Array[Vector3] = []
var chimney_rng := RandomNumberGenerator.new()
var chimney_count := 0
var active_chimney_count := 0

const WEATHERED_METER_RATIO := 0.30

var weathered_meter_positions: Array[Vector3] = []
var weathered_meter_rng := RandomNumberGenerator.new()

var clean_meter_transforms: Array[Transform3D] = []
var clean_meter_colors: Array[Color] = []

var worn_meter_transforms: Array[Transform3D] = []
var worn_meter_colors: Array[Color] = []

const ANTENNA_RATIO := 0.35
const AC_RATIO := 0.25
const RECESSED_METER_RATIO := 0.60

const METAL := Color("#92999e")
const DARK_METAL := Color("#454b50")
const AC_BODY := Color("#d5d7d4")
const AC_GRILLE := Color("#555b60")
const AC_FAN := Color("#25292d")

var city: Node3D
var rng := RandomNumberGenerator.new()

var antenna_positions: Array[Vector3] = []
var ac_positions: Array[Vector3] = []

var antenna_count := 0
var ac_count := 0

var recessed_meter_positions: Array[Vector3] = []
var recessed_meter_count := 0
var external_meter_count := 0
var meter_rng := RandomNumberGenerator.new()


func _init(city_node: Node3D, seed_value: int) -> void:
	city = city_node
	rng.seed = seed_value + 79317
	meter_rng.seed = seed_value + 41983
	chimney_rng.seed = seed_value + 71983
	weathered_meter_rng.seed = seed_value + 51983


func select_houses(candidates: Array[Vector3]) -> void:
	var chimney_candidates: Array[Vector3] = candidates.duplicate()

	for i in range(chimney_candidates.size() - 1, 0, -1):
		var j := chimney_rng.randi_range(0, i)
		var temporary := chimney_candidates[i]
		chimney_candidates[i] = chimney_candidates[j]
		chimney_candidates[j] = temporary

	chimney_positions.clear()

	for i in range(roundi(chimney_candidates.size() * CHIMNEY_RATIO)):
		chimney_positions.append(chimney_candidates[i])

	var wear_candidates: Array[Vector3] = candidates.duplicate()
	weathered_meter_positions.clear()

	for i in range(wear_candidates.size() - 1, 0, -1):
		var j := weathered_meter_rng.randi_range(0, i)
		var temporary := wear_candidates[i]
		wear_candidates[i] = wear_candidates[j]
		wear_candidates[j] = temporary

	for i in range(roundi(wear_candidates.size() * WEATHERED_METER_RATIO)):
		weathered_meter_positions.append(wear_candidates[i])

	antenna_positions = select_positions(candidates, ANTENNA_RATIO)
	ac_positions = select_positions(candidates, AC_RATIO)

	var shuffled: Array[Vector3] = candidates.duplicate()

	for i in range(shuffled.size() - 1, 0, -1):
		var j := meter_rng.randi_range(0, i)
		var temporary := shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = temporary

	recessed_meter_positions.clear()

	for i in range(roundi(shuffled.size() * RECESSED_METER_RATIO)):
		recessed_meter_positions.append(shuffled[i])



func select_positions(
	candidates: Array[Vector3],
	ratio: float
) -> Array[Vector3]:
	var shuffled: Array[Vector3] = candidates.duplicate()

	for i in range(shuffled.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temporary := shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = temporary

	var selected: Array[Vector3] = []

	for i in range(roundi(shuffled.size() * ratio)):
		selected.append(shuffled[i])

	return selected


func generate(
	origin: Vector3,
	width: float,
	height: float,
	depth: float
) -> void:
	if antenna_positions.has(origin):
		create_antenna(origin, width, height, depth)
		antenna_count += 1

	if ac_positions.has(origin):
		create_air_conditioner(origin, width, height, depth)
		ac_count += 1


func create_antenna(
	origin: Vector3,
	width: float,
	height: float,
	depth: float
) -> void:
	var mast_height := rng.randf_range(1.2, 1.9)

	var base := origin + Vector3(
		rng.randf_range(-width * 0.3, width * 0.3),
		height + 0.7,
		rng.randf_range(-depth * 0.3, depth * 0.3)
	)

	create_antenna_at(base, mast_height)


func generate_roof_antenna(
	house_origin: Vector3,
	roof_position: Vector3
) -> void:

	if not antenna_positions.has(house_origin):
		return

	create_antenna_at(
		roof_position,
		rng.randf_range(1.2, 1.9)
	)

	antenna_count += 1


func create_antenna_at(
	base: Vector3,
	mast_height: float
) -> void:
	var rotation_basis := Basis(
		Vector3.UP,
		rng.randf_range(0.0, TAU)
	)

	part(
		base,
		rotation_basis,
		Vector3(0, mast_height * 0.5, 0),
		Vector3(0.045, mast_height, 0.045),
		METAL
	)

	part(
		base,
		rotation_basis,
		Vector3(0, mast_height, 0),
		Vector3(1.45, 0.035, 0.035),
		METAL
	)

	for i in range(6):
		var element_width := lerpf(
			0.85, 0.35, float(i) / 5.0
		)

		part(
			base,
			rotation_basis,
			Vector3(-0.65 + float(i) * 0.25, mast_height, 0),
			Vector3(0.025, 0.025, element_width),
			METAL
		)

	part(
		base,
		rotation_basis,
		Vector3(-0.7, mast_height, 0),
		Vector3(0.035, 0.65, 0.035),
		METAL
	)


func create_air_conditioner(
	origin: Vector3,
	width: float,
	height: float,
	depth: float
) -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0

	var base := origin + Vector3(
		side * (width * 0.5 + 0.23),
		height * 0.65,
		rng.randf_range(-depth * 0.3, depth * 0.3)
	)

	var rotation_basis := Basis(
		Vector3.UP,
		side * PI / 2.0
	)

	# External condenser housing.
	part(
		base, rotation_basis,
		Vector3.ZERO,
		Vector3(0.85, 0.58, 0.34),
		AC_BODY
	)

	# Dark ventilation opening.
	part(
		base, rotation_basis,
		Vector3(-0.13, 0, 0.177),
		Vector3(0.49, 0.46, 0.015),
		AC_FAN
	)

	# Front protective grille.
	for i in range(9):
		part(
			base, rotation_basis,
			Vector3(-0.13, -0.2 + float(i) * 0.05, 0.19),
			Vector3(0.49, 0.012, 0.018),
			AC_GRILLE
		)

	# Service panel.
	part(
		base, rotation_basis,
		Vector3(0.27, 0, 0.18),
		Vector3(0.18, 0.46, 0.025),
		AC_BODY.darkened(0.12)
	)

	# Wall mounting brackets.
	for bracket_side in [-1.0, 1.0]:
		part(
			base, rotation_basis,
			Vector3(bracket_side * 0.29, -0.32, -0.04),
			Vector3(0.045, 0.06, 0.45),
			DARK_METAL
		)

		part(
			base, rotation_basis,
			Vector3(bracket_side * 0.29, -0.48, -0.19),
			Vector3(0.045, 0.3, 0.05),
			DARK_METAL
		)

	# Insulated refrigerant conduit.
	part(
		base, rotation_basis,
		Vector3(0.49, -0.12, -0.19),
		Vector3(0.07, 0.65, 0.07),
		AC_BODY
	)


func generate_power_meter(
	house_origin: Vector3,
	base: Vector3,
	size_value: Vector3
) -> void:
	var recessed := recessed_meter_positions.has(house_origin)
	var side := -1.0 if meter_rng.randf() < 0.5 else 1.0

	var horizontal_offset := side * (
		size_value.x * 0.5 - 0.38
	)

	var mounting_height := meter_rng.randf_range(1.35, 1.55)

	var origin := base + Vector3(
		horizontal_offset,
		mounting_height,
		size_value.z * 0.5
	)

	var rotation_basis := Basis.IDENTITY

	var housing_depth := 0.055 if recessed else 0.16

	var housing_color := Color("#a2a5a3").darkened(
		meter_rng.randf_range(0.0, 0.22)
	)

	var dark_color := Color("#41474b")
	var front := housing_depth

	# Housing.
	meter_part(house_origin, 
		origin, rotation_basis,
		Vector3(0, 0, housing_depth * 0.5),
		Vector3(0.42, 0.58, housing_depth),
		housing_color
	)

	# Front cover.
	meter_part(house_origin, 
		origin, rotation_basis,
		Vector3(0, 0, front + 0.012),
		Vector3(0.39, 0.55, 0.024),
		housing_color.lightened(0.08)
	)

	# Meter window frame.
	part(
		origin, rotation_basis,
		Vector3(0, 0.105, front + 0.029),
		Vector3(0.29, 0.23, 0.018),
		dark_color
	)

	# Opaque tinted window.
	part(
		origin, rotation_basis,
		Vector3(0, 0.105, front + 0.042),
		Vector3(0.25, 0.19, 0.012),
		Color("#778582")
	)

	# Digital meter display.
	part(
		origin, rotation_basis,
		Vector3(0, 0.135, front + 0.052),
		Vector3(0.18, 0.055, 0.008),
		Color("#293b35")
	)

	# Display segments.
	for digit in range(5):
		part(
			origin, rotation_basis,
			Vector3(-0.064 + float(digit) * 0.032, 0.135, front + 0.058),
			Vector3(0.012, 0.026, 0.004),
			Color("#a6b6a0")
		)

	# Status indicator without emission.
	part(
		origin, rotation_basis,
		Vector3(0.075, 0.055, front + 0.052),
		Vector3(0.018, 0.018, 0.008),
		Color("#8b302b")
	)

	# Lower service cover.
	meter_part(house_origin, 
		origin, rotation_basis,
		Vector3(0, -0.155, front + 0.028),
		Vector3(0.31, 0.18, 0.012),
		housing_color.darkened(0.14)
	)

	# Electrical warning label.
	part(
		origin, rotation_basis,
		Vector3(0, -0.155, front + 0.039),
		Vector3(0.09, 0.09, 0.006),
		Color("#d9b43d")
	)

	# Electrical warning symbol.
	var warning_segments: Array[Vector4] = [
		Vector4(0.006, -0.136, 0.037, -0.45),
		Vector4(0.000, -0.155, 0.028, PI * 0.5),
		Vector4(-0.006, -0.174, 0.037, -0.45)
	]

	for segment in warning_segments:
		var segment_basis := (
			rotation_basis
			* Basis(Vector3.BACK, segment.w)
		)

		var segment_origin := origin + rotation_basis * Vector3(
			segment.x,
			segment.y,
			front + 0.045
		)

		part(
			segment_origin,
			segment_basis,
			Vector3.ZERO,
			Vector3(0.009, segment.z, 0.004),
			Color("#252525")
		)

	# Cover fasteners.
	for x in [-0.17, 0.17]:
		for y in [-0.24, 0.24]:
			part(
				origin, rotation_basis,
				Vector3(x, y, front + 0.029),
				Vector3(0.018, 0.018, 0.008),
				dark_color
			)

	# Upper electrical conduit.
	var upper_length := maxf(
		0.15,
		size_value.y + 0.2 - mounting_height - 0.29
	)

	part(
		origin, rotation_basis,
		Vector3(0, 0.29 + upper_length * 0.5, 0.025),
		Vector3(0.045, upper_length, 0.045),
		housing_color.darkened(0.20)
	)

	power_connections[house_origin] = origin + Vector3(
		0,
		0.29 + upper_length,
		0.025
	)

	# Lower electrical conduit.
	var lower_length := mounting_height - 0.49

	part(
		origin, rotation_basis,
		Vector3(0, -0.29 - lower_length * 0.5, 0.025),
		Vector3(0.045, lower_length, 0.045),
		housing_color.darkened(0.20)
	)

	if recessed:
		recessed_meter_count += 1
	else:
		external_meter_count += 1


func part(
	origin: Vector3,
	rotation_basis: Basis,
	offset: Vector3,
	size_value: Vector3,
	color: Color
) -> void:
	city.box_transforms.append(
		Transform3D(
			rotation_basis * Basis.IDENTITY.scaled(size_value),
			origin + rotation_basis * offset
		)
	)

	city.box_colors.append(color)


func print_summary() -> void:
	print(
		"[ResidentialChimneys] Total: ", chimney_count,
		" | Active: ", active_chimney_count,
		" | Inactive: ", chimney_count - active_chimney_count
	)

	print(
		"[ResidentialDetails] Antennas: ",
		antenna_count,
		" | Air conditioners: ",
		ac_count
	)


	print(
		"[PowerMeters] Recessed: ", recessed_meter_count,
		" | External: ", external_meter_count,
		" | Total: ", recessed_meter_count + external_meter_count
	)



func meter_part(
	house_origin: Vector3,
	origin: Vector3,
	rotation_basis: Basis,
	offset: Vector3,
	size_value: Vector3,
	color: Color
) -> void:
	var transform := Transform3D(
		rotation_basis * Basis.IDENTITY.scaled(size_value),
		origin + rotation_basis * offset
	)

	if weathered_meter_positions.has(house_origin):
		worn_meter_transforms.append(transform)
		worn_meter_colors.append(color)
	else:
		clean_meter_transforms.append(transform)
		clean_meter_colors.append(color)


func create_meter_material(texture_path: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(texture_path) as Texture2D
	material.vertex_color_use_as_albedo = true
	material.metallic = 0.25
	material.roughness = 0.85
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


func create_meter_batches() -> void:
	var folder := "res://assets/textures/environment/power_meter_metal/"

	create_meter_batch(
		"ResidentialCleanMeterBatch",
		clean_meter_transforms,
		clean_meter_colors,
		create_meter_material(folder + "Metal049A_Color.jpg")
	)

	create_meter_batch(
		"ResidentialWornMeterBatch",
		worn_meter_transforms,
		worn_meter_colors,
		create_meter_material(folder + "Metal049A_Weathered.jpg")
	)

	print(
		"[PowerMeterMaterials] Clean: ", clean_meter_transforms.size() / 3,
		" | Weathered: ", worn_meter_transforms.size() / 3,
		" | Components: ",
		clean_meter_transforms.size() + worn_meter_transforms.size()
	)


func create_meter_batch(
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


func generate_roof_chimney(
	house_origin: Vector3,
	roof_position: Vector3
) -> void:
	if not chimney_positions.has(house_origin):
		return

	var height := chimney_rng.randf_range(0.8, 1.2)

	var chimney := Node3D.new()
	chimney.name = "ResidentialChimney"
	city.add_child(chimney)
	chimney.position = roof_position

	var body := BoxMesh.new()
	body.size = Vector3(0.55, height + 0.4, 0.55)

	var visual := MeshInstance3D.new()
	visual.mesh = body
	visual.material_override = preload(
		"res://assets/materials/environment/residential_bricks.tres"
	)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	chimney.add_child(visual)
	visual.position.y = height * 0.5 - 0.2

	# Metal cap supports.
	for x in [-0.21, 0.21]:
		for z in [-0.21, 0.21]:
			part(
				roof_position,
				Basis.IDENTITY,
				Vector3(x, height + 0.1, z),
				Vector3(0.045, 0.2, 0.045),
				DARK_METAL
			)

	# Protective chimney cap.
	part(
		roof_position,
		Basis.IDENTITY,
		Vector3(0, height + 0.23, 0),
		Vector3(0.70, 0.06, 0.70),
		DARK_METAL
	)

	chimney_count += 1

	if house_origin == chimney_positions[0]:
		create_residential_smoke(
			chimney,
			height + 0.30
		)
		active_chimney_count += 1

	print(
		"[ResidentialChimney] Position: ",
		roof_position,
		" | Active: ",
		house_origin == chimney_positions[0]
	)


func create_residential_smoke(
	parent: Node3D,
	height: float
) -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "ResidentialSmoke"
	smoke.emitting = false
	smoke.amount = 6
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.fixed_fps = 15
	smoke.local_coords = false

	smoke.direction = Vector3(0.2, 1.0, 0.1).normalized()
	smoke.spread = 12.0

	smoke.gravity = Vector3(0.08, 0.02, 0.04)
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.65

	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.0

	var gradient := Gradient.new()

	gradient.offsets = PackedFloat32Array([
		0.0, 0.15, 0.5, 1.0
	])

	gradient.colors = PackedColorArray([
		Color(0.8, 0.8, 0.8, 0.0),
		Color(0.8, 0.8, 0.8, 0.25),
		Color(0.75, 0.75, 0.75, 0.12),
		Color(0.7, 0.7, 0.7, 0.0)
	])

	smoke.color_ramp = gradient

	var growth := Curve.new()
	growth.add_point(Vector2(0.0, 0.25))
	growth.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = growth

	var mesh := IndustrialSmoke.new().create_smoke_mesh()
	mesh.size = Vector2(1.1, 1.1)

	smoke.mesh = mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = 80.0

	parent.add_child(smoke)
	smoke.position.y = height
	smoke.emitting = true
