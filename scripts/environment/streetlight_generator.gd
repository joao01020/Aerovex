extends Node3D

@export var pole_height: float = 7.0
@export var active_light_limit: int = 12

var lamp_positions: Array[Vector3] = []
var lights: Array[OmniLight3D] = []

var geometry_transforms: Array[Transform3D] = []
var lamp_transforms: Array[Transform3D] = []

const LIGHT_COLORS: Array[Color] = [
	Color("#fff0ce"),
	Color("#ffd18a"),
	Color("#fff1d6")
]

var lamp_color_indices: Array[int] = []
var lamp_materials: Array[StandardMaterial3D] = []

var update_timer: float = 0.0

@onready var atmosphere = $"../Atmosphere"


func _ready() -> void:
	generate_streetlights()
	assign_lamp_colors()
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

			create_pole(
				Vector3(road + 4.6, 0.2, p),
				Vector3.LEFT
			)

			create_pole(
				Vector3(p, 0.2, road + 4.6),
				Vector3.FORWARD
			)


func create_pole(
	base: Vector3,
	direction: Vector3
) -> void:
	add_geometry(
		base + Vector3(0, pole_height / 2.0, 0),
		Vector3(0.16, pole_height, 0.16)
	)

	add_geometry(
		base + Vector3(0, 0.25, 0),
		Vector3(0.35, 0.5, 0.35)
	)

	var arm := base + Vector3(0, pole_height, 0)

	var arm_size := Vector3(
		absf(direction.x) * 1.6 + 0.12,
		0.12,
		absf(direction.z) * 1.6 + 0.12
	)

	add_geometry(
		arm + direction * 0.8,
		arm_size
	)

	var lamp := arm + direction * 1.6

	var lamp_size := Vector3(
		absf(direction.x) * 0.65 + 0.3,
		0.18,
		absf(direction.z) * 0.65 + 0.3
	)

	add_geometry(lamp, lamp_size)

	lamp_transforms.append(
		Transform3D(
			Basis.IDENTITY.scaled(
				Vector3(
					lamp_size.x * 0.85,
					0.06,
					lamp_size.z * 0.85
				)
			),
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
	shape.size = Vector3(0.16, pole_height, 0.16)

	var collider := CollisionShape3D.new()
	collider.shape = shape

	body.add_child(collider)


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


func create_batches() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#69737c")
	metal.metallic = 0.3
	metal.roughness = 0.8

	create_batch(
		geometry_transforms,
		metal,
		"StreetlightGeometry"
	)

	for color_index in range(LIGHT_COLORS.size()):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#e3dfd2")
		material.emission_enabled = true
		material.emission = LIGHT_COLORS[color_index]
		material.emission_energy_multiplier = 0.0

		lamp_materials.append(material)

		var transforms: Array[Transform3D] = []

		for i in range(lamp_transforms.size()):
			if lamp_color_indices[i] == color_index:
				transforms.append(lamp_transforms[i])

		if not transforms.is_empty():
			create_batch(
				transforms,
				material,
				"StreetlightLamps_%d" % color_index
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
	for i in range(active_light_limit):
		var light := OmniLight3D.new()

		light.light_color = Color("#fff0ce")
		light.light_energy = 1.8
		light.omni_range = 14.0
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		light.visible = false

		add_child(light)
		lights.append(light)


func _process(delta: float) -> void:
	update_timer += delta

	if update_timer < 0.25:
		return

	update_timer = 0.0
	update_lighting()


func update_lighting() -> void:
	if not is_instance_valid(atmosphere):
		return

	if not atmosphere.has_method("get_daylight"):
		return

	var daylight: float = atmosphere.get_daylight()

	var intensity := 1.0 - smoothstep(
		0.15,
		0.65,
		daylight
	)

	for material in lamp_materials:
		material.emission_energy_multiplier = intensity * 3.0

	if intensity < 0.01:
		for light in lights:
			light.visible = false

		return

	var camera := get_viewport().get_camera_3d()

	if camera == null:
		return

	var camera_position := camera.global_position

	var candidates: Array[int] = []

	for i in range(lamp_positions.size()):
		candidates.append(i)

	candidates.sort_custom(
		func(a: int, b: int) -> bool:
			return (
				lamp_positions[a].distance_squared_to(camera_position)
				< lamp_positions[b].distance_squared_to(camera_position)
			)
	)

	for i in range(lights.size()):
		var light := lights[i]

		if i >= candidates.size():
			light.visible = false
			continue

		var lamp_index := candidates[i]
		var lamp_position := lamp_positions[lamp_index]
		var distance := lamp_position.distance_to(camera_position)

		light.position = lamp_position
		light.light_color = LIGHT_COLORS[lamp_color_indices[lamp_index]]
		light.visible = distance < 100.0
		light.light_energy = intensity * 1.8
