extends Node3D

@export var rotor_speed: float = 65.0

var rotors: Array[Node3D] = []

var rotor_health: Array[float] = [
	100.0, 100.0, 100.0, 100.0
]

var carbon_fiber: StandardMaterial3D
var graphite: StandardMaterial3D
var dark: StandardMaterial3D
var metal: StandardMaterial3D
var glass: StandardMaterial3D
var red_led: StandardMaterial3D
var green_led: StandardMaterial3D

func _ready() -> void:
	create_materials()
	create_body()
	create_arms()
	create_camera()
	create_landing_gear()
	create_underbody()

func create_materials() -> void:
	carbon_fiber = preload(
		"res://assets/materials/drone/carbon_fiber.tres"
	).duplicate() as StandardMaterial3D

	graphite = preload(
		"res://assets/materials/drone/plastic.tres"
	).duplicate() as StandardMaterial3D

	dark = make_material(
		Color("#14171b"), 0.1, 0.65
	)

	metal = make_material(
		Color("#8a9096"), 0.85, 0.25
	)

	glass = make_material(
		Color("#102b40"), 0.65, 0.08
	)

	red_led = make_material(
		Color("#ff2020"), 0.0, 0.3
	)
	red_led.emission_enabled = true
	red_led.emission = Color("#ff2020")
	red_led.emission_energy_multiplier = 2.0

	green_led = make_material(
		Color("#20ff70"), 0.0, 0.3
	)
	green_led.emission_enabled = true
	green_led.emission = Color("#20ff70")
	green_led.emission_energy_multiplier = 2.0

func create_body() -> void:
	# Main aerodynamic shell.
	make_sphere(
		self,
		Vector3(0, 0.03, 0),
		Vector3(0.65, 0.24, 1.05),
		graphite
	)

	# Lower chassis.
	make_sphere(
		self,
		Vector3(0, -0.065, 0.02),
		Vector3(0.56, 0.14, 0.92),
		dark
	)

	# Upper battery compartment.
	make_box(
		self,
		Vector3(0, 0.13, 0.12),
		Vector3(0.38, 0.045, 0.48),
		graphite
	)

	# Battery indicators.
	for i in range(4):
		make_box(
			self,
			Vector3(-0.09 + i * 0.06, 0.16, 0.15),
			Vector3(0.025, 0.012, 0.045),
			green_led
		)

	# Cooling vents.
	for i in range(6):
		for side in [-1.0, 1.0]:
			make_box(
				self,
				Vector3(
					side * 0.29,
					0.035,
					-0.22 + i * 0.075
				),
				Vector3(0.045, 0.035, 0.035),
				dark
			)

func create_arms() -> void:
	var positions: Array[Vector3] = [
		Vector3(-0.73, 0.025, -0.67),
		Vector3(0.73, 0.025, -0.67),
		Vector3(-0.73, 0.025, 0.67),
		Vector3(0.73, 0.025, 0.67)
	]

	for i in range(positions.size()):
		var endpoint := positions[i]

		var start := Vector3(
			signf(endpoint.x) * 0.23,
			0.0,
			signf(endpoint.z) * 0.23
		)

		var center := (start + endpoint) * 0.5
		var direction := endpoint - start

		var arm := make_box(
			self,
			center,
			Vector3(
				0.13,
				0.085,
				direction.length()
			),
			carbon_fiber
		)

		arm.rotation.y = atan2(
			direction.x,
			direction.z
		)

		# Motor housing.
		make_cylinder(
			self,
			endpoint,
			0.115,
			0.12,
			graphite
		)

		# Metallic motor ring.
		make_cylinder(
			self,
			endpoint + Vector3(0, 0.055, 0),
			0.105,
			0.035,
			metal
		)

		# Motor shaft.
		make_cylinder(
			self,
			endpoint + Vector3(0, 0.09, 0),
			0.045,
			0.065,
			dark
		)

		create_propeller(
			endpoint + Vector3(0, 0.13, 0)
		)

		# Navigation light.
		var led_material := red_led if i < 2 else green_led

		make_sphere(
			self,
			endpoint + Vector3(0, -0.065, 0),
			Vector3(0.08, 0.025, 0.08),
			led_material
		)

func create_propeller(pos: Vector3) -> void:
	var rotor := Node3D.new()
	add_child(rotor)
	rotor.position = pos

	rotors.append(rotor)

	# Central propeller hub.
	make_cylinder(
		rotor,
		Vector3.ZERO,
		0.065,
		0.035,
		dark
	)

	for side in [-1.0, 1.0]:
		var blade := make_sphere(
			rotor,
			Vector3(side * 0.17, 0, 0),
			Vector3(0.32, 0.018, 0.075),
			dark
		)

		blade.rotation.y = side * 0.12

		# Metallic blade tips.
		make_box(
			rotor,
			Vector3(side * 0.30, 0.008, 0),
			Vector3(0.035, 0.008, 0.035),
			metal
		)

func create_camera() -> void:
	# Gimbal support.
	make_box(
		self,
		Vector3(0, -0.08, -0.40),
		Vector3(0.26, 0.08, 0.16),
		graphite
	)

	# Camera housing.
	make_sphere(
		self,
		Vector3(0, -0.14, -0.48),
		Vector3(0.24, 0.18, 0.20),
		dark
	)

	# External lens ring.
	var lens_ring := make_cylinder(
		self,
		Vector3(0, -0.14, -0.57),
		0.075,
		0.035,
		metal
	)
	lens_ring.rotation.x = PI / 2.0

	# Optical glass.
	var lens := make_cylinder(
		self,
		Vector3(0, -0.14, -0.595),
		0.055,
		0.025,
		glass
	)
	lens.rotation.x = PI / 2.0

	# Front obstacle sensors.
	for side in [-1.0, 1.0]:
		make_sphere(
			self,
			Vector3(side * 0.19, 0.035, -0.43),
			Vector3(0.09, 0.07, 0.06),
			glass
		)

func create_landing_gear() -> void:
	for x in [-0.23, 0.23]:
		for z in [-0.32, 0.32]:
			var leg := make_box(
				self,
				Vector3(x, -0.135, z),
				Vector3(0.055, 0.15, 0.075),
				graphite
			)

			leg.rotation.z = -signf(x) * 0.18

			make_box(
				self,
				Vector3(x + signf(x) * 0.014, -0.215, z),
				Vector3(0.085, 0.03, 0.14),
				dark
			)

			make_box(
				self,
				Vector3(x, -0.075, z),
				Vector3(0.11, 0.045, 0.15),
				carbon_fiber
			)


func create_underbody() -> void:
	# Lower protective panel.
	make_box(
		self,
		Vector3(0, -0.112, 0.04),
		Vector3(0.36, 0.055, 0.58),
		carbon_fiber
	)

	# Electronics compartment.
	make_box(
		self,
		Vector3(0, -0.15, 0.13),
		Vector3(0.28, 0.045, 0.31),
		graphite
	)

	# Cooling slots.
	for i in range(5):
		make_box(
			self,
			Vector3(0, -0.175, 0.04 + i * 0.043),
			Vector3(0.19, 0.008, 0.018),
			dark
		)

	# Downward optical sensor module.
	make_box(
		self,
		Vector3(0, -0.145, -0.20),
		Vector3(0.25, 0.075, 0.15),
		dark
	)

	for side in [-1.0, 1.0]:
		make_cylinder(
			self,
			Vector3(side * 0.07, -0.187, -0.20),
			0.035, 0.018, metal
		)

		make_cylinder(
			self,
			Vector3(side * 0.07, -0.198, -0.20),
			0.025, 0.012, glass
		)

	# Lower chassis fasteners.
	for x in [-0.15, 0.15]:
		for z in [-0.21, 0.29]:
			make_cylinder(
				self,
				Vector3(x, -0.143, z),
				0.012, 0.009, metal
			)

	# Camera mounting brackets.
	for side in [-1.0, 1.0]:
		make_box(
			self,
			Vector3(side * 0.135, -0.125, -0.46),
			Vector3(0.035, 0.13, 0.095),
			graphite
		)

		var pivot := make_cylinder(
			self,
			Vector3(side * 0.145, -0.14, -0.48),
			0.037, 0.025, metal
		)

		pivot.rotation.z = PI / 2.0

	print("[DroneVisual] Underbody details generated")

func _process(delta: float) -> void:
	var power: float = get_parent().get_rotor_power()

	for i in range(rotors.size()):
		var direction := 1.0 if i == 0 or i == 3 else -1.0

		rotors[i].rotate_y(
			rotor_speed * direction * delta * rotor_health[i] / 100.0 * power
		)

func make_material(
	color: Color,
	metallic: float,
	roughness: float
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func make_box(
	parent: Node3D,
	pos: Vector3,
	dimensions: Vector3,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return add_mesh(parent, pos, mesh, material)

func make_sphere(
	parent: Node3D,
	pos: Vector3,
	dimensions: Vector3,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12

	var visual := add_mesh(
		parent, pos, mesh, material
	)

	visual.scale = dimensions
	return visual

func make_cylinder(
	parent: Node3D,
	pos: Vector3,
	radius: float,
	height: float,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24

	return add_mesh(
		parent, pos, mesh, material
	)

func add_mesh(
	parent: Node3D,
	pos: Vector3,
	mesh: Mesh,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.material_override = material

	parent.add_child(visual)
	visual.position = pos

	return visual


func update_damage(
	integrity: float,
	motors: Array,
	spawn_debris: bool = true
) -> void:
	carbon_fiber.albedo_color = Color.WHITE.lerp(
		Color("#555555"),
		clampf(1.0 - integrity / 100.0, 0.0, 1.0)
	)

	graphite.albedo_color = Color.WHITE.lerp(
		Color("#181819"),
		1.0 - integrity / 100.0
	)

	for i in range(rotors.size()):
		rotor_health[i] = float(motors[i])

		var rotor := rotors[i]

		# Each rotor contains:
		# Hub, blade, tip, blade, tip.

		if rotor_health[i] <= 60.0:
			detach_propeller_blade(rotor.get_child(1), spawn_debris)
			rotor.get_child(2).hide()

		if rotor_health[i] <= 20.0:
			detach_propeller_blade(rotor.get_child(3), spawn_debris)
			rotor.get_child(4).hide()

func repair_visual() -> void:
	carbon_fiber.albedo_color = Color.WHITE
	graphite.albedo_color = Color.WHITE

	for i in range(rotors.size()):
		rotor_health[i] = 100.0

		for child in rotors[i].get_children():
			if child is Node3D:
				child.show()


func detach_propeller_blade(
	blade: MeshInstance3D,
	spawn_debris: bool = true
) -> void:
	if not blade.visible:
		return

	var effects := get_parent().get_node_or_null(
		"CrashEffects"
	)

	if spawn_debris and is_instance_valid(effects):
		effects.detach_blade(blade)

	blade.hide()
