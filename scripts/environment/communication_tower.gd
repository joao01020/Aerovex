extends Node3D

@export var tower_height: float = 35.0
@export var base_width: float = 6.0
@export var top_width: float = 1.2
@export var sections: int = 10

@export var location := Vector2(155.0, -140.0)

var red := Color("#b53632")
var white := Color("#deded9")
var metal := Color("#737b82")

var transforms: Array[Transform3D] = []
var colors: Array[Color] = []

var beacon: MeshInstance3D
var beacon_time: float = 0.0

@onready var terrain = $"../Terrain"


func _ready() -> void:
	position = Vector3(
		location.x,
		terrain.get_height(location.x, location.y),
		location.y
	)

	create_foundation()
	create_structure()
	create_antennas()
	create_geometry_batch()
	create_beacon()

	print("[Tower] Communication tower initialized")


func _process(delta: float) -> void:
	beacon_time += delta
	beacon.visible = fmod(beacon_time, 1.5) < 0.35


func create_foundation() -> void:
	var lowest := 0.0

	for x in [-4.0, 4.0]:
		for z in [-4.0, 4.0]:
			var ground: float = terrain.get_height(
				position.x + x,
				position.z + z
			)

			lowest = minf(lowest, ground - position.y)

	var depth := absf(lowest) + 1.5

	add_box(
		Vector3(0, 0.5 - depth / 2.0, 0),
		Vector3(8, depth, 8),
		Color("#96938c"),
		true
	)


func get_corner(level: int, corner: int) -> Vector3:
	var progress := float(level) / float(sections)
	var width := lerpf(base_width, top_width, progress)
	var angle := float(corner) * TAU / 4.0 + PI / 4.0
	var radius := width / sqrt(2.0)

	return Vector3(
		cos(angle) * radius,
		0.5 + progress * tower_height,
		sin(angle) * radius
	)


func create_structure() -> void:
	for level in range(sections):
		var color := red if level % 2 == 0 else white

		for corner in range(4):
			var next := (corner + 1) % 4

			var a := get_corner(level, corner)
			var b := get_corner(level + 1, corner)
			var c := get_corner(level, next)
			var d := get_corner(level + 1, next)

			# Vertical supports.
			add_beam(a, b, 0.22, color, true)

			# Horizontal supports.
			add_beam(a, c, 0.15, color, true)

			# Cross bracing.
			add_beam(a, d, 0.10, color, true)
			add_beam(c, b, 0.10, color, true)

	for corner in range(4):
		add_beam(
			get_corner(sections, corner),
			get_corner(sections, (corner + 1) % 4),
			0.15,
			white,
			true
		)


func create_antennas() -> void:
	for i in range(3):
		var angle := float(i) * TAU / 3.0

		var direction := Vector3(
			cos(angle),
			0,
			sin(angle)
		)

		var center := direction * 1.4
		center.y = tower_height - 3.0

		add_beam(
			Vector3(0, center.y, 0),
			center,
			0.12,
			metal,
			true
		)

		add_box(
			center,
			Vector3(0.45, 2.5, 0.45),
			white,
			true
		)

	# Upper antenna mast.
	add_beam(
		Vector3(0, tower_height + 0.5, 0),
		Vector3(0, tower_height + 2.5, 0),
		0.12,
		metal,
		true
	)


func add_beam(
	start: Vector3,
	end: Vector3,
	thickness: float,
	color: Color,
	collision: bool
) -> void:
	var direction := end - start
	var length := direction.length()

	if length < 0.001:
		return

	var rotation := Basis(
		Quaternion(Vector3.UP, direction.normalized())
	)

	var size := Vector3(thickness, length, thickness)

	var pose := Transform3D(
		rotation,
		(start + end) / 2.0
	)

	add_geometry(pose, size, color, collision)


func add_box(
	center: Vector3,
	size: Vector3,
	color: Color,
	collision: bool
) -> void:
	add_geometry(
		Transform3D(Basis.IDENTITY, center),
		size,
		color,
		collision
	)


func add_geometry(
	pose: Transform3D,
	size: Vector3,
	color: Color,
	collision: bool
) -> void:
	transforms.append(
		Transform3D(
			pose.basis * Basis.from_scale(size),
			pose.origin
		)
	)

	colors.append(color)

	if not collision:
		return

	var body := StaticBody3D.new()
	add_child(body)
	body.transform = pose

	var shape := BoxShape3D.new()
	shape.size = size

	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


func create_geometry_batch() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = 0.25
	material.roughness = 0.7

	mesh.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()

	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, colors[i])

	var visual := MultiMeshInstance3D.new()
	visual.name = "TowerGeometryBatch"
	visual.multimesh = batch
	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	add_child(visual)

	print("[Tower] Geometry instances: ", transforms.size())


func create_beacon() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44

	var material := StandardMaterial3D.new()
	material.albedo_color = Color.RED
	material.emission_enabled = true
	material.emission = Color.RED
	material.emission_energy_multiplier = 4.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	beacon = MeshInstance3D.new()
	beacon.mesh = mesh
	beacon.material_override = material

	add_child(beacon)

	beacon.position = Vector3(
		0,
		tower_height + 2.7,
		0
	)
