extends Node3D

@export var pole_height: float = 7.0
const WORKING_RATIO := 0.10
const FAULTY_RATIO := 0.10

enum LampState { OFF, WORKING, FAULTY }

var lamp_states: Array[int] = []
var active_lamp_indices: Array[int] = []
var faulty_timers: Dictionary = {}
var faulty_levels: Dictionary = {}
var faulty_rng := RandomNumberGenerator.new()
var lamp_visual_materials: Dictionary = {}

var lamp_positions: Array[Vector3] = []
var pole_bases: Array[Vector3] = []
var lights: Array[Light3D] = []

var geometry_transforms: Array[Transform3D] = []
var lamp_transforms: Array[Transform3D] = []

const LIGHT_COLORS: Array[Color] = [
	Color("#fff0ce"),
	Color("#ffd18a"),
	Color("#fff1d6")
]

var lamp_color_indices: Array[int] = []

var update_timer: float = 0.0

@onready var atmosphere = $"../Atmosphere"


func _ready() -> void:
	generate_streetlights()
	assign_lamp_colors()
	assign_lamp_states()
	create_batches()
	create_light_pool()

	print(
		"[Streetlights] Poles: ",
		lamp_positions.size()
	)


func generate_streetlights() -> void:
	for road in [-54.0, -18.0, 18.0, 54.0]:
		for index in range(5):
			var p := -72.0 + float(index) * 36.0 + 3.0

			var vertical := Vector3(road + 4.6, 0.2, p)
			var horizontal := Vector3(p, 0.2, road + 4.6)

			if not is_residential_area(vertical):
				create_pole(vertical, Vector3.LEFT)

			if not is_residential_area(horizontal):
				create_pole(horizontal, Vector3.FORWARD)

	var layout = preload(
		"res://scripts/environment/layout/organic_residential_layout.gd"
	)

	var placed: Array[Vector3] = []

	for index in range(layout.ROUTES.size()):
		var curve: Curve3D = layout.create_curve(index)
		var distance := 12.0

		while distance < curve.get_baked_length() - 15.0:
			var point := curve.sample_baked(distance)
			var previous := curve.sample_baked(distance - 1.0)
			var next := curve.sample_baked(distance + 1.0)

			var tangent := (next - previous).normalized()
			var side := tangent.cross(Vector3.UP)

			var base: Vector3 = point + side * (
				layout.ROAD_WIDTH * 0.5 + 1.2
			)

			base.y = 0.2

			var valid: bool = (
				is_residential_area(base)
				and layout.distance_to_road(base)
					> layout.ROAD_WIDTH * 0.5 + 0.5
				and base.distance_to(layout.PLAYER_RESIDENCE) > 8.0
			)

			for existing in placed:
				if existing.distance_to(base) < 12.0:
					valid = false
					break

			if valid:
				for x in [29.5, 42.5, 65.5, 78.5]:
					for z in [-42.5, -29.5, -6.5, 6.5, 29.5, 42.5]:
						var house := Vector3(x, 0.0, z)

						if not layout.can_place_house(house):
							continue

						if base.distance_to(house) < 6.8:
							valid = false

			if valid:
				create_pole(base, -side)
				placed.append(base)

			distance += 20.0

	print("[OrganicStreetlights] Poles: ", placed.size())


func is_residential_area(point: Vector3) -> bool:
	return point.x > 22.0 and absf(point.z) < 50.0


func create_pole(
	base: Vector3,
	direction: Vector3
) -> void:
	var city := get_node_or_null("../City")

	if city != null and city.has_method("is_urban_cleanup_point"):
		if city.call("is_urban_cleanup_point", base):
			print("[UrbanCleanup] Streetlight removed: ", base)
			return

	pole_bases.append(base)

	add_geometry(
		base + Vector3(0, pole_height / 2.0, 0),
		Vector3(0.16, pole_height, 0.16)
	)

	add_geometry(
		base + Vector3(0, 0.10, 0),
		Vector3(0.35, 0.80, 0.35)
	)

	var arm := base + Vector3(0, pole_height, 0)

	var heading := Vector3(direction.x, 0, direction.z).normalized()
	var rotation := Basis.looking_at(heading, Vector3.UP)

	# Orient the arm along the road-facing direction.
	geometry_transforms.append(
		Transform3D(
			rotation.scaled_local(Vector3(0.12, 0.12, 1.72)),
			arm + heading * 0.8
		)
	)

	var lamp := arm + heading * 1.6

	# Keep consistent housing dimensions at every orientation.
	geometry_transforms.append(
		Transform3D(
			rotation.scaled_local(Vector3(0.30, 0.18, 0.65)),
			lamp
		)
	)

	# Align the light diffuser with the housing.
	lamp_transforms.append(
		Transform3D(
			rotation.scaled_local(Vector3(0.255, 0.06, 0.5525)),
			lamp - Vector3(0, 0.10, 0)
		)
	)

	lamp_positions.append(
		lamp - Vector3(0, 0.35, 0)
	)

	# Physical collision for the pole.
	var body := StaticBody3D.new()
	add_child(body)

	body.position = (
		base + Vector3(0, pole_height / 2.0, 0)
	)

	var shape := BoxShape3D.new()
	shape.size = Vector3(0.16, pole_height + 0.30, 0.16)

	var collider := CollisionShape3D.new()
	collider.shape = shape

	body.add_child(collider)

	# INFRASTRUCTURE_COLLISION_V2
	collider.position.y = -0.15

	add_structure_collision(
		body,
		base + Vector3(0, 0.10, 0) - body.position,
		Vector3(0.35, 0.80, 0.35)
	)

	add_structure_collision(
		body,
		arm + heading * 0.8 - body.position,
		Vector3(0.12, 0.12, 1.72),
		rotation
	)

	add_structure_collision(
		body,
		lamp - body.position,
		Vector3(0.30, 0.24, 0.65),
		rotation
	)


func add_geometry(
	center: Vector3,
	size: Vector3
) -> void:
	geometry_transforms.append(
		Transform3D(
			Basis.IDENTITY.scaled(size),
			center
		)
	)


func assign_lamp_colors() -> void:
	lamp_color_indices.clear()

	var count := lamp_positions.size()
	var current_count := roundi(count * 0.50)
	var warm_count := roundi(count * 0.35)

	for i in range(count):
		if i < current_count:
			lamp_color_indices.append(0)
		elif i < current_count + warm_count:
			lamp_color_indices.append(1)
		else:
			lamp_color_indices.append(2)

	var color_rng := RandomNumberGenerator.new()
	color_rng.seed = 82731

	for i in range(count - 1, 0, -1):
		var j := color_rng.randi_range(0, i)
		var temporary := lamp_color_indices[i]
		lamp_color_indices[i] = lamp_color_indices[j]
		lamp_color_indices[j] = temporary


func assign_lamp_states() -> void:
	var city = get_node("../City")
	var spacing: float = city.block_size + city.road_width
	var center := float(city.blocks - 1) / 2.0
	var middle := floori(float(city.blocks) / 2.0)

	var commercial_centers: Array[Vector3] = []
	var park_centers: Array[Vector3] = []

	for x in range(city.blocks):
		for z in range(city.blocks):
			var origin := Vector3(
				(float(x) - center) * spacing,
				0.0,
				(float(z) - center) * spacing
			)

			if z == city.blocks - 1:
				park_centers.append(origin)
			elif z > 0 and x <= middle:
				if x != middle or z != middle:
					commercial_centers.append(origin)

	lamp_states.resize(lamp_positions.size())
	lamp_states.fill(LampState.OFF)

	var selection_rng := RandomNumberGenerator.new()
	selection_rng.seed = 913827

	var working_candidates: Array[int] = []
	var faulty_candidates: Array[int] = []

	for i in range(lamp_positions.size()):
		var park_distance := distance_to_zone(
			lamp_positions[i], park_centers, city.block_size
		)

		var commercial_distance := distance_to_zone(
			lamp_positions[i], commercial_centers, city.block_size
		)

		if park_distance <= 8.0:
			faulty_candidates.append(i)
		elif commercial_distance <= 8.0:
			working_candidates.append(i)

	shuffle_candidates(working_candidates, selection_rng)
	shuffle_candidates(faulty_candidates, selection_rng)

	var working_count := mini(
		roundi(lamp_positions.size() * WORKING_RATIO),
		working_candidates.size()
	)

	var faulty_count := mini(
		roundi(lamp_positions.size() * FAULTY_RATIO),
		faulty_candidates.size()
	)

	for i in range(working_count):
		lamp_states[working_candidates[i]] = LampState.WORKING

	for i in range(faulty_count):
		lamp_states[faulty_candidates[i]] = LampState.FAULTY

	faulty_rng.seed = 182731

	print(
		"[Streetlights] Working: ", working_count,
		" | Faulty: ", faulty_count,
		" | Off: ", lamp_positions.size() - working_count - faulty_count
	)


func distance_to_zone(
	position_value: Vector3,
	centers: Array[Vector3],
	block_width: float
) -> float:
	var nearest := INF
	var half_width := block_width * 0.5

	for center in centers:
		var dx := maxf(
			absf(position_value.x - center.x) - half_width, 0.0
		)
		var dz := maxf(
			absf(position_value.z - center.z) - half_width, 0.0
		)

		nearest = minf(nearest, Vector2(dx, dz).length())

	return nearest


func shuffle_candidates(
	candidates: Array[int],
	selection_rng: RandomNumberGenerator
) -> void:
	for i in range(candidates.size() - 1, 0, -1):
		var j := selection_rng.randi_range(0, i)
		var temporary := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = temporary


func create_batches() -> void:
	var metal := preload(
		"res://assets/materials/environment/streetlight_metal.tres"
	)

	create_batch(
		geometry_transforms,
		metal,
		"StreetlightGeometry"
	)

	var off_material := StandardMaterial3D.new()
	off_material.albedo_color = Color("#e3dfd2")

	var off_transforms: Array[Transform3D] = []

	for i in range(lamp_transforms.size()):
		if lamp_states[i] == LampState.OFF:
			off_transforms.append(lamp_transforms[i])
			continue

		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#e3dfd2")
		material.emission_enabled = true
		material.emission = LIGHT_COLORS[lamp_color_indices[i]]
		material.emission_energy_multiplier = 0.0

		lamp_visual_materials[i] = material

		var transforms: Array[Transform3D] = [
			lamp_transforms[i]
		]

		create_batch(
			transforms,
			material,
			"StreetlightLamp_%d" % i
		)

	if not off_transforms.is_empty():
		create_batch(
			off_transforms,
			off_material,
			"StreetlightLampsOff"
		)


func create_batch(
	transforms: Array[Transform3D],
	material: Material,
	batch_name: String
) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()

	for i in range(transforms.size()):
		batch.set_instance_transform(
			i,
			transforms[i]
		)

	var visual := MultiMeshInstance3D.new()

	visual.name = batch_name
	visual.multimesh = batch
	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	add_child(visual)


func create_light_pool() -> void:
	for i in range(lamp_positions.size()):
		if lamp_states[i] == LampState.OFF:
			continue

		var light: Light3D
		var spot := SpotLight3D.new()
		spot.spot_range = 14.0
		spot.spot_angle = 55.0
		spot.spot_attenuation = 1.5
		spot.rotation_degrees.x = -90.0
		light = spot
		light.name = "Streetlight_%d" % i
		light.position = lamp_positions[i]
		light.light_color = LIGHT_COLORS[lamp_color_indices[i]]
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.visible = false

		add_child(light)
		lights.append(light)
		active_lamp_indices.append(i)

		if lamp_states[i] == LampState.FAULTY:
			faulty_timers[i] = faulty_rng.randf_range(0.5, 4.0)
			faulty_levels[i] = 1.0

	print("[Streetlights] Fixed light sources: ", lights.size())


func _process(delta: float) -> void:
	update_timer += delta

	if update_timer < 0.1:
		return

	var elapsed := update_timer
	update_timer = 0.0

	update_lighting(elapsed)


func update_lighting(elapsed: float) -> void:
	if not is_instance_valid(atmosphere):
		return

	var daylight: float = atmosphere.get_daylight()
	var intensity := 1.0 - smoothstep(0.15, 0.65, daylight)

	var disabled := (
		"--disable-streetlights" in OS.get_cmdline_user_args()
	)

	for i in range(lights.size()):
		var lamp_index := active_lamp_indices[i]
		var light := lights[i]
		var level := 1.0

		if lamp_states[lamp_index] == LampState.FAULTY:
			faulty_timers[lamp_index] -= elapsed

			if faulty_timers[lamp_index] <= 0.0:
				if faulty_levels[lamp_index] > 0.0:
					faulty_levels[lamp_index] = 0.0
					faulty_timers[lamp_index] = (
						faulty_rng.randf_range(0.3, 3.5)
					)
				else:
					faulty_levels[lamp_index] = (
						faulty_rng.randf_range(0.35, 1.0)
					)
					faulty_timers[lamp_index] = (
						faulty_rng.randf_range(0.2, 5.0)
					)

			level = float(faulty_levels[lamp_index])

		var energy := intensity * level

		if disabled:
			energy = 0.0

		light.visible = energy > 0.01
		light.light_energy = energy * 1.8

		var material: StandardMaterial3D = (
			lamp_visual_materials[lamp_index]
		)

		material.emission_energy_multiplier = energy * 3.0


func add_structure_collision(
	body: StaticBody3D,
	center: Vector3,
	dimensions: Vector3,
	orientation: Basis = Basis.IDENTITY
) -> void:
	var shape := BoxShape3D.new()
	shape.size = dimensions

	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(
		orientation,
		center
	)

	body.add_child(collider)
