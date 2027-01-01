extends RefCounted

const CORPORATE_METAL = preload(
    "res://assets/materials/environment/corporate_metal.tres"
)

const POSITION := Vector3(-42.5, 0, -29.5)

const GRAPHITE := Color("#292f35")
const FRAME := Color("#87939b")
const GLASS := Color("#638496")
const WHITE := Color("#edf8ff")
const ACCENT := Color("#43cbb8")


func generate(
	city: Node3D,
	origin: Vector3,
	width: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = "CorporateFacade"
	city.add_child(root)
	root.position = origin + Vector3(-width * 0.5, 0, 0)
	root.rotation.y = -PI / 2.0

	var graphite := create_material(GRAPHITE)
	var glass := create_material(GLASS)
	var metal: StandardMaterial3D = CORPORATE_METAL
	var white := create_material(WHITE, true)
	var accent := create_material(ACCENT, true)

	var facade_width := depth * 0.88

	# Ground-floor cladding.
	box(
		root,
		Vector3(0, 1.7, 0.09),
		Vector3(facade_width, 2.8, 0.12),
		graphite
	)

	# Glazed entrance.
	for index in range(6):
		var x := (float(index) - 2.5) * facade_width / 6.0

		box(
			root,
			Vector3(x, 1.50, 0.22),
			Vector3(facade_width / 6.0 - 0.07, 2.30, 0.06),
			glass
		)

	for index in range(7):
		var x := (float(index) / 6.0 - 0.5) * facade_width

		box(
			root,
			Vector3(x, 1.50, 0.31),
			Vector3(0.065, 2.30, 0.10),
			metal
		)

	for y in [0.32, 2.67]:
		box(
			root,
			Vector3(0, y, 0.31),
			Vector3(facade_width, 0.08, 0.10),
			metal
		)

	# Central door handles.
	for side in [-1.0, 1.0]:
		box(
			root,
			Vector3(side * 0.16, 1.4, 0.35),
			Vector3(0.045, 0.55, 0.08),
			metal
		)

	# Modern corporate signage.
	box(
		root,
		Vector3(0, 2.98, 0.20),
		Vector3(facade_width, 0.60, 0.30),
		graphite
	)

	var lettering := TextMesh.new()
	lettering.text = "CORP"
	lettering.font_size = 96
	lettering.pixel_size = 0.005
	lettering.depth = 0.055
	lettering.material = white

	var sign_mesh := MeshInstance3D.new()
	sign_mesh.mesh = lettering
	sign_mesh.position = Vector3(0, 2.98, 0.42)
	sign_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sign_mesh)

	# Corporate accent lighting.
	box(
		root,
		Vector3(-1.10, 2.98, 0.39),
		Vector3(0.045, 0.36, 0.035),
		accent
	)

	box(
		root,
		Vector3(0, 2.70, 0.39),
		Vector3(facade_width - 0.25, 0.025, 0.035),
		accent
	)

	if "--disable-commercial-batching" not in OS.get_cmdline_user_args():
		var batcher = preload(
			"res://scripts/environment/optimization/static_mesh_batcher.gd"
		)
		batcher.merge_children(root)

	print("[CorporateFacade] Illuminated signage generated.")


func create_material(
	color: Color,
	emissive: bool = false
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.45
	material.metallic = 0.35

	if emissive:
		material.emission_enabled = false
		material.emission = color
		material.emission_energy_multiplier = 1.8
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

	return material


func box(
	root: Node3D,
	location: Vector3,
	dimensions: Vector3,
	material: StandardMaterial3D
) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = location
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)
