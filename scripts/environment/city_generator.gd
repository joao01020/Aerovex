extends Node3D

const CityMapData = preload(
	"res://scripts/navigation/city_map_data.gd"
)

const BuildingGenerator = preload(
	"res://scripts/environment/buildings/building_generator.gd"
)

const ReconnaissanceBuilding = preload(
    "res://scripts/environment/buildings/reconnaissance_building.gd"
)

const RECONNAISSANCE_POSITION := Vector3(-42.5, 0, -29.5)

var building_generator: RefCounted

@export var city_seed: int = 2026
@export var blocks: int = 5
@export var block_size: float = 28.0
@export var road_width: float = 8.0
@export var min_height: float = 12.0
@export var max_height: float = 30.0

var rng := RandomNumberGenerator.new()
var window_transforms: Array[Transform3D] = []

var glass_transforms: Array[Transform3D] = []
var glass_colors: Array[Color] = []

var box_transforms: Array[Transform3D] = []
var box_colors: Array[Color] = []


var building_colors: Array[Color] = [
	Color("#626973"),
	Color("#8b9299"),
	Color("#b0b4b8"),
	Color("#474f59"),
	Color("#a69b8d")
]

func _ready() -> void:
	rng.seed = city_seed
	building_generator = BuildingGenerator.new(
		self,
		city_seed
	)
	create_box(
		Vector3(0, -0.025, 0),
		Vector3(172, 0.06, 172),
		Color("#30343a"),
		false
	)

	generate_city()
	create_windows_batch()
	create_roads()
	create_boxes_batch()
	create_glass_batch()

func generate_city() -> void:
	var spacing := block_size + road_width
	var center := float(blocks - 1) / 2.0
	var middle := floori(float(blocks) / 2.0)

	for x in range(blocks):
		for z in range(blocks):
			var origin := Vector3(
				(float(x) - center) * spacing,
				0.0,
				(float(z) - center) * spacing
			)

			create_box(
				origin + Vector3(0, 0.1, 0),
				Vector3(block_size, 0.2, block_size),
				Color("#92969a"),
				true
			)

			if x == middle and z == middle:
				continue

			if z == 0:
				create_industrial_block(origin)
			elif z == blocks - 1:
				create_park_block(origin)
			elif x > middle:
				create_residential_block(origin)
			else:
				create_commercial_block(origin)


func create_commercial_block(origin: Vector3) -> void:
	for bx in range(2):
		for bz in range(2):
			var offset := Vector3(
				(float(bx) - 0.5) * 13.0,
				0.0,
				(float(bz) - 0.5) * 13.0
			)

			var building_position := origin + offset

			if building_position.distance_to(RECONNAISSANCE_POSITION) < 0.1:
				create_reconnaissance_building(building_position)
				continue

			create_building(building_position)


func create_residential_block(origin: Vector3) -> void:
	for bx in range(2):
		for bz in range(2):
			var offset := Vector3(
				(float(bx) - 0.5) * 13.0,
				0.0,
				(float(bz) - 0.5) * 13.0
			)

			var house_position := origin + offset

			if house_position.distance_to(
					Vector3(29.5, 0, -6.5)
			) < 0.1:
					continue

			create_house(house_position)


func create_house(origin: Vector3) -> void:
	var width := rng.randf_range(7.0, 9.0)
	var depth := rng.randf_range(7.0, 9.0)
	var height := rng.randf_range(3.0, 4.5)

	var colors: Array[Color] = [
		Color("#d5c3a5"),
		Color("#d9d6ce"),
		Color("#b9c5bd"),
		Color("#c9a99b")
	]

	var color := colors[
		rng.randi_range(0, colors.size() - 1)
	]

	create_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(width, height, depth),
		color,
		true
	)

	create_box(
		origin + Vector3(0, height + 0.45, 0),
		Vector3(width + 0.6, 0.5, depth + 0.6),
		Color("#805347"),
		true
	)

	create_box(
		origin + Vector3(0, 1.3, -depth / 2.0 - 0.03),
		Vector3(1.2, 2.2, 0.06),
		Color("#51483e"),
		false
	)

	for side in [-1.0, 1.0]:
		add_window(
			origin + Vector3(
				side * width * 0.28,
				1.9,
				-depth / 2.0 - 0.02
			),
			PI
		)

		add_window(
			origin + Vector3(
				side * width * 0.28,
				1.9,
				depth / 2.0 + 0.02
			),
			0.0
		)


func create_industrial_block(origin: Vector3) -> void:
	var height := rng.randf_range(5.0, 8.0)

	create_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(22, height, 19),
		Color("#858e96"),
		true
	)

	create_box(
		origin + Vector3(0, height + 0.45, 0),
		Vector3(23, 0.5, 20),
		Color("#535d66"),
		true
	)

	for i in range(3):
		var x := (float(i) - 1.0) * 6.0

		create_box(
			origin + Vector3(x, 2.2, -9.54),
			Vector3(4.5, 4.0, 0.08),
			Color("#414a52"),
			false
		)

		for row in range(8):
			create_box(
				origin + Vector3(
					x,
					0.5 + float(row) * 0.5,
					-9.59
				),
				Vector3(4.4, 0.04, 0.03),
				Color("#68747e"),
				false
			)


func create_park_block(origin: Vector3) -> void:
	create_box(
		origin + Vector3(0, 0.23, 0),
		Vector3(26, 0.06, 26),
		Color("#64834d"),
		false
	)

	var path_color := Color("#c4b8a1")

	create_box(
		origin + Vector3(0, 0.28, 0),
		Vector3(2.5, 0.04, 26),
		path_color,
		false
	)

	create_box(
		origin + Vector3(0, 0.28, 0),
		Vector3(26, 0.04, 2.5),
		path_color,
		false
	)

	for x in [-8.0, 8.0]:
		for z in [-8.0, 8.0]:
			create_tree(origin + Vector3(x, 0, z))


func create_tree(origin: Vector3) -> void:
	var height := rng.randf_range(2.5, 3.5)

	create_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(0.45, height, 0.45),
		Color("#6b5037"),
		true
	)

	create_box(
		origin + Vector3(0, height + 0.5, 0),
		Vector3(3.0, 2.5, 3.0),
		Color("#416b38"),
		true
	)

	create_box(
		origin + Vector3(0, height + 2.0, 0),
		Vector3(2.0, 1.5, 2.0),
		Color("#527e42"),
		true
	)


func create_building(origin: Vector3) -> void:
	building_generator.call(
		"generate",
		origin,
		min_height,
		max_height
	)


func add_window(pos: Vector3, angle: float) -> void:
	window_transforms.append(
		Transform3D(Basis(Vector3.UP, angle), pos)
	)

func create_windows_batch() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.1, 1.4)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#29465c")
	material.metallic = 0.0
	material.roughness = 0.8
	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = window_transforms.size()

	for i in range(window_transforms.size()):
		batch.set_instance_transform(i, window_transforms[i])

	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.name = "CityWindowsBatch"
	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(visual)

func create_roads() -> void:
	var spacing := block_size + road_width
	var center := float(blocks - 1) / 2.0
	var extent := center * spacing + block_size / 2.0

	for i in range(blocks - 1):
		var road := (float(i) - center + 0.5) * spacing

		for j in range(-int(extent), int(extent), 6):
			var p := float(j)

			create_box(
				Vector3(road, 0.015, p),
				Vector3(0.15, 0.02, 3.0),
				Color("#e5cf75"),
				false
			)

			create_box(
				Vector3(p, 0.015, road),
				Vector3(3.0, 0.02, 0.15),
				Color("#e5cf75"),
				false
			)

func create_box(
	position_value: Vector3,
	size_value: Vector3,
	color: Color,
	collision: bool
) -> void:
	var transform_value := Transform3D(
		Basis.IDENTITY.scaled(size_value),
		position_value
	)

	box_transforms.append(transform_value)
	box_colors.append(color)

	if not collision:
		return

	var body := StaticBody3D.new()
	add_child(body)
	body.position = position_value

	var shape := BoxShape3D.new()
	shape.size = size_value

	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


func create_boxes_batch() -> void:
	if box_transforms.is_empty():
		return

	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE

	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85

	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = box_transforms.size()

	for i in range(box_transforms.size()):
		batch.set_instance_transform(
			i,
			box_transforms[i]
		)

		batch.set_instance_color(
			i,
			box_colors[i]
		)

	var visual := MultiMeshInstance3D.new()
	visual.name = "CityGeometryBatch"
	visual.multimesh = batch

	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	add_child(visual)

	print(
		"[City] Batched geometry: ",
		box_transforms.size(),
		" instances"
	)

	box_transforms.clear()
	box_colors.clear()


func create_glass(
	position_value: Vector3,
	size_value: Vector3,
	color: Color
) -> void:
	glass_transforms.append(
		Transform3D(
			Basis.IDENTITY.scaled(size_value),
			position_value
		)
	)

	glass_colors.append(color)


func create_glass_batch() -> void:
	if glass_transforms.is_empty():
		return

	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE

	var material := ShaderMaterial.new()

	material.shader = preload(
		"res://assets/shaders/building_glass.gdshader"
	)

	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = glass_transforms.size()

	for i in range(glass_transforms.size()):
		batch.set_instance_transform(
			i,
			glass_transforms[i]
		)

		batch.set_instance_color(
			i,
			glass_colors[i]
		)

	var visual := MultiMeshInstance3D.new()
	visual.name = "ReflectiveGlassBatch"
	visual.multimesh = batch

	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	add_child(visual)

	print(
		"[Glass] Reflective instances: ",
		glass_transforms.size()
	)

	glass_transforms.clear()
	glass_colors.clear()


func get_map_data() -> CityMapData:
	return CityMapData.new(
		blocks,
		block_size,
		road_width
	)


func create_reconnaissance_building(origin: Vector3) -> void:
	var box_count := box_transforms.size()
	var glass_count := glass_transforms.size()
	var child_count := get_child_count()

	# Preserve the procedural generator sequence.
	create_building(origin)

	box_transforms.resize(box_count)
	box_colors.resize(box_count)
	glass_transforms.resize(glass_count)
	glass_colors.resize(glass_count)

	while get_child_count() > child_count:
		var generated := get_child(child_count)
		remove_child(generated)
		generated.free()

	var building := ReconnaissanceBuilding.new()
	building.name = "ReconnaissanceBuilding"
	building.position = origin + Vector3(0, 0.2, 0)
	add_child(building)
