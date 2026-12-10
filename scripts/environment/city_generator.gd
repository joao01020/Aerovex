extends Node3D

@export var city_seed: int = 2026
@export var blocks: int = 5
@export var block_size: float = 28.0
@export var road_width: float = 8.0
@export var min_height: float = 5.0
@export var max_height: float = 30.0

var rng := RandomNumberGenerator.new()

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

func generate_city() -> void:
	var spacing := block_size + road_width
	var center := float(blocks - 1) / 2.0

	for x in range(blocks):
		for z in range(blocks):
			var origin := Vector3(
				(float(x) - center) * spacing,
				0.0,
				(float(z) - center) * spacing
			)

			create_block(origin)

			# Preserve the central takeoff area.
			if x == blocks / 2 and z == blocks / 2:
				continue

			for bx in range(2):
				for bz in range(2):
					var offset := Vector3(
						(float(bx) - 0.5) * 13.0,
						0.0,
						(float(bz) - 0.5) * 13.0
					)

					create_building(origin + offset)

func create_block(origin: Vector3) -> void:
	create_box(
		origin + Vector3(0, 0.1, 0),
		Vector3(block_size, 0.2, block_size),
		Color("#777c80"),
		false
	)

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
