extends RefCounted

const POSITION := Vector3(0, 0, -72)

const WALL := Color("#414b55")
const FRAME := Color("#89939b")
const DARK := Color("#252c32")
const GLASS := Color("#63879c")
const CONCRETE := Color("#969a9d")
const METAL := Color("#69747d")
const YELLOW := Color("#c9a438")

var city: Node3D
var origin: Vector3
var root: Node3D
var fan_rotors: Array[Node3D] = []


func generate(owner: Node3D, location: Vector3) -> void:
	city = owner
	origin = location

	root = Node3D.new()
	root.name = "DataCenter"
	city.add_child(root)
	root.position = origin
	root.rotation.y = PI

	create_structure()
	create_facade()
	create_entrance()
	create_cooling_system()
	animate_cooling_fans()
	create_backup_generators()
	create_security_perimeter()

	if "--disable-industrial-batching" not in OS.get_cmdline_user_args():
		var batcher = preload("res://scripts/environment/optimization/static_mesh_batcher.gd")
		var removed: int = batcher.merge_children(root)
		print("[DataCenter] Visuals removed: ", removed)

	print("[DataCenter] Facility generated at: ", origin)


func create_structure() -> void:
	box(Vector3(0, 0.15, 0), Vector3(23, 0.3, 26), CONCRETE, true)
	box(Vector3(0, 3.7, 0), Vector3(20, 6.8, 16), WALL, true)
	box(Vector3(0, 7.25, 0), Vector3(20.5, 0.3, 16.5), DARK, true)

	for side in [-1.0, 1.0]:
		box(
			Vector3(side * 10.1, 7.55, 0),
			Vector3(0.2, 0.4, 16.5),
			FRAME
		)

		box(
			Vector3(0, 7.55, side * 8.15),
			Vector3(20.2, 0.4, 0.2),
			FRAME
		)


func create_facade() -> void:
	for index in range(10):
		var x := -9.0 + float(index) * 2.0

		city.create_facade_panels(
			root.to_global(Vector3(x, 4.65, -8.06)),
			Vector3(1.94, 4.5, 0.12),
			METAL
		)

		city.create_facade_panels(
			root.to_global(Vector3(x, 3.7, 8.06)),
			Vector3(1.94, 6.5, 0.12),
			METAL
		)

	for side in [-1.0, 1.0]:
		for index in range(8):
			var z := -7.0 + float(index) * 2.0

			city.create_facade_panels(
				root.to_global(Vector3(side * 10.06, 3.7, z)),
				Vector3(0.12, 6.5, 1.94),
				METAL
			)

	box(
		Vector3(0, 5.8, -8.19),
		Vector3(8.0, 1.1, 0.18),
		DARK
	)

	var label := Label3D.new()
	label.text = "DATA CENTER"
	label.font_size = 96
	label.pixel_size = 0.008
	label.modulate = Color("#e2e8ed")
	label.outline_size = 0
	label.position = Vector3(0, 5.8, -8.30)
	label.rotation.y = PI
	root.add_child(label)


func create_entrance() -> void:
	box(
		Vector3(0, 1.65, -8.15),
		Vector3(6.2, 2.7, 0.3),
		DARK
	)

	for index in range(4):
		var x := -2.25 + float(index) * 1.5

		city.create_glass(
			root.to_global(Vector3(x, 1.65, -8.34)),
			Vector3(1.42, 2.55, 0.08),
			GLASS
		)

	for index in range(5):
		box(
			Vector3(-3.0 + float(index) * 1.5, 1.65, -8.42),
			Vector3(0.08, 2.7, 0.12),
			FRAME
		)

	for y in [0.35, 2.98]:
		box(
			Vector3(0, y, -8.42),
			Vector3(6.1, 0.10, 0.12),
			FRAME
		)

	box(
		Vector3(0, 3.25, -9.0),
		Vector3(7.0, 0.22, 2.0),
		DARK
	)

	for side in [-1.0, 1.0]:
		box(
			Vector3(side * 0.22, 1.5, -8.49),
			Vector3(0.045, 0.45, 0.08),
			FRAME
		)

		box(
			Vector3(side * 3.2, 1.65, -9.7),
			Vector3(0.15, 3.1, 0.15),
			METAL,
			true
		)


func create_cooling_system() -> void:
	for row in range(2):
		for column in range(3):
			var center := Vector3(
				-6.0 + float(column) * 6.0,
				8.0,
				-3.0 + float(row) * 6.0
			)

			box(center, Vector3(3.8, 1.2, 2.5), METAL, true)

			for side in [-1.0, 1.0]:
				box(
					center + Vector3(0, 0, side * 1.27),
					Vector3(3.5, 0.85, 0.04),
					DARK
				)

				for index in range(12):
					box(
						center + Vector3(
							-1.65 + float(index) * 0.30,
							0,
							side * 1.30
						),
						Vector3(0.08, 0.8, 0.06),
						FRAME
					)

				create_fan(
					center + Vector3(side * 0.95, 0.64, 0)
				)


func create_fan(center: Vector3) -> void:
	cylinder(center, 0.82, 0.10, DARK)

	var rotor := Node3D.new()
	rotor.name = "CoolingFanRotor"
	rotor.position = center + Vector3.UP * 0.075
	root.add_child(rotor)
	fan_rotors.append(rotor)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.17, 0.035, 0.58)
	mesh.material = material(FRAME)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in range(6):
		var angle := float(index) * TAU / 6.0

		var transform_value := Transform3D(
			Basis(Vector3.UP, angle),
			Vector3(
				sin(angle) * 0.42,
				0,
				cos(angle) * 0.42
			)
		)

		surface.append_from(mesh, 0, transform_value)

	surface.set_material(material(FRAME))

	var blades := MeshInstance3D.new()
	blades.mesh = surface.commit()
	blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotor.add_child(blades)

	cylinder(center + Vector3.UP * 0.07, 0.15, 0.10, METAL)


func animate_cooling_fans() -> void:
	var tween := root.create_tween()
	tween.set_loops()
	tween.tween_method(update_fan_rotation, 0.0, TAU, 0.85)


func update_fan_rotation(angle: float) -> void:
	for index in range(fan_rotors.size()):
		var direction := 1.0 if index % 2 == 0 else -1.0
		fan_rotors[index].rotation.y = angle * direction + float(index) * 0.73


func create_backup_generators() -> void:
	for side in [-1.0, 1.0]:
		var center := Vector3(side * 5.0, 1.4, 10.5)

		box(
			center - Vector3.UP * 0.95,
			Vector3(5.6, 0.3, 2.8),
			CONCRETE,
			true
		)

		box(center, Vector3(5.0, 1.8, 2.3), METAL, true)

		box(
			center + Vector3(0, 0.93, 0),
			Vector3(5.1, 0.12, 2.4),
			DARK
		)

		for index in range(10):
			box(
				center + Vector3(
					-2.1 + float(index) * 0.19,
					0,
					1.17
				),
				Vector3(0.08, 1.1, 0.05),
				DARK
			)

		box(
			center + Vector3(1.1, 0.15, 1.17),
			Vector3(1.5, 1.3, 0.06),
			FRAME
		)

		box(
			center + Vector3(1.65, 0.15, 1.23),
			Vector3(0.06, 0.32, 0.08),
			DARK
		)

		box(
			center + Vector3(-1.9, 1.35, 0),
			Vector3(0.24, 0.9, 0.24),
			DARK
		)

		for edge in [-1.0, 1.0]:
			box(
				center + Vector3(edge * 2.4, -0.7, 1.19),
				Vector3(0.16, 0.22, 0.06),
				YELLOW
			)


func create_security_perimeter() -> void:
	for side in [-1.0, 1.0]:
		for index in range(21):
			box(
				Vector3(side * 11.2, 1.55, 7.0 + float(index) * 0.28),
				Vector3(0.06, 2.5, 0.06),
				METAL
			)

		for y in [0.55, 2.7]:
			box(
				Vector3(side * 11.2, y, 9.8),
				Vector3(0.10, 0.10, 5.7),
				FRAME
			)

		add_collision(
			Vector3(side * 11.2, 1.55, 9.8),
			Vector3(0.12, 2.5, 5.7)
		)

		box(
			Vector3(side * 10.6, 1.55, 7.0),
			Vector3(1.2, 2.5, 0.12),
			METAL,
			true
		)

	for index in range(81):
		var x := -11.2 + float(index) * 0.28

		if absf(x) < 2.0:
			continue

		box(
			Vector3(x, 1.55, 12.6),
			Vector3(0.06, 2.5, 0.06),
			METAL
		)

	for side in [-1.0, 1.0]:
		for y in [0.55, 2.7]:
			box(
				Vector3(side * 6.6, y, 12.6),
				Vector3(9.2, 0.10, 0.10),
				FRAME
			)

		add_collision(
			Vector3(side * 6.6, 1.55, 12.6),
			Vector3(9.2, 2.5, 0.12)
		)

		box(
			Vector3(side * 2.0, 1.55, 12.6),
			Vector3(0.18, 2.5, 0.18),
			DARK,
			true
		)

	# Closed technical access gate.
	for index in range(15):
		box(
			Vector3(-1.96 + float(index) * 0.28, 1.55, 12.6),
			Vector3(0.07, 2.5, 0.07),
			DARK
		)

	for y in [0.45, 1.55, 2.7]:
		box(
			Vector3(0, y, 12.6),
			Vector3(4.0, 0.12, 0.12),
			DARK
		)

	add_collision(
		Vector3(0, 1.55, 12.6),
		Vector3(4.0, 2.5, 0.15)
	)


func box(
	location: Vector3,
	dimensions: Vector3,
	color: Color,
	collision: bool = false
) -> void:
	city.create_box(root.to_global(location), dimensions, color, collision)


func add_collision(location: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = location

	var shape := BoxShape3D.new()
	shape.size = dimensions

	var collider := CollisionShape3D.new()
	collider.shape = shape

	body.add_child(collider)
	root.add_child(body)


func cylinder(
	location: Vector3,
	radius: float,
	height: float,
	color: Color
) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 0

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material(color)
	visual.position = location
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)


var materials: Dictionary = {}


func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.metallic = 0.35
		result.roughness = 0.65
		materials[color] = result

	return materials[color]
