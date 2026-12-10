extends Node3D

@export var city_seed: int = 2026
@export var blocks: int = 5
@export var block_size: float = 28.0
@export var road_width: float = 8.0
@export var min_height: float = 5.0
@export var max_height: float = 30.0

var rng := RandomNumberGenerator.new()
var window_transforms: Array[Transform3D] = []

var building_colors: Array[Color] = [
	Color("#626973"),
	Color("#8b9299"),
	Color("#b0b4b8"),
	Color("#474f59"),
	Color("#a69b8d")
]

func _ready() -> void:
	rng.seed = city_seed
	generate_city()
	create_windows_batch()
	create_roads()
	create_helipad()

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

			for bx in range(2):
				for bz in range(2):
					var offset := Vector3(
						(float(bx) - 0.5) * 13.0,
						0.0,
						(float(bz) - 0.5) * 13.0
					)

					create_building(origin + offset)

func create_building(origin: Vector3) -> void:
	var height := rng.randf_range(min_height, max_height)
	var width := rng.randf_range(8.0, 11.0)
	var depth := rng.randf_range(8.0, 11.0)

	var color := building_colors[
		rng.randi_range(0, building_colors.size() - 1)
	]

	create_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(width, height, depth),
		color,
		true
	)

	# Rooftop structure.
	create_box(
		origin + Vector3(0, height + 0.7, 0),
		Vector3(width * 0.35, 1.0, depth * 0.35),
		color.darkened(0.25),
		true
	)

	var floors := floori(height / 2.5)

	for floor_index in range(floors):
		var y := 1.5 + float(floor_index) * 2.5

		for column in range(4):
			var x := (float(column) - 1.5) * width / 4.5
			var z := (float(column) - 1.5) * depth / 4.5

			add_window(
				origin + Vector3(x, y, depth / 2.0 + 0.02),
				0.0
			)

			add_window(
				origin + Vector3(x, y, -depth / 2.0 - 0.02),
				PI
			)

			add_window(
				origin + Vector3(width / 2.0 + 0.02, y, z),
				PI / 2.0
			)

			add_window(
				origin + Vector3(-width / 2.0 - 0.02, y, z),
				-PI / 2.0
			)

func add_window(pos: Vector3, angle: float) -> void:
	window_transforms.append(
		Transform3D(Basis(Vector3.UP, angle), pos)
	)

func create_windows_batch() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.1, 1.4, 0.04)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#29465c")
	material.metallic = 0.35
	material.roughness = 0.25
	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = window_transforms.size()

	for i in range(window_transforms.size()):
		batch.set_instance_transform(i, window_transforms[i])

	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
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

func create_helipad() -> void:
	create_box(
		Vector3(0, 0.21, 0),
		Vector3(8, 0.02, 8),
		Color("#303840"),
		false
	)

	var white := Color("#eeeeee")

	create_box(
		Vector3(-1, 0.24, 0),
		Vector3(0.35, 0.02, 3),
		white,
		false
	)

	create_box(
		Vector3(1, 0.24, 0),
		Vector3(0.35, 0.02, 3),
		white,
		false
	)

	create_box(
		Vector3(0, 0.24, 0),
		Vector3(2, 0.02, 0.35),
		white,
		false
	)

func create_box(
	position_value: Vector3,
	size_value: Vector3,
	color: Color,
	collision: bool
) -> void:
	var root: Node3D

	if collision:
		root = StaticBody3D.new()
	else:
		root = Node3D.new()

	add_child(root)
	root.position = position_value

	var mesh := BoxMesh.new()
	mesh.size = size_value

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	root.add_child(visual)

	if collision:
		var shape := BoxShape3D.new()
		shape.size = size_value

		var collider := CollisionShape3D.new()
		collider.shape = shape
		root.add_child(collider)
