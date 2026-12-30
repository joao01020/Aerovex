extends RefCounted

const PANEL_COLOR := Color("#142c3c")
const FRAME_COLOR := Color("#778894")
const LIGHT_COLOR := Color("#dcefff")


func generate(
        city: Node3D,
        origin: Vector3,
        plan_scale: Vector3 = Vector3.ONE
) -> void:
	var root := Node3D.new()
	root.name = "BankFacade"
	city.add_child(root)
	root.position = origin + Vector3(0, 3.85, -5.65 * plan_scale.z)

	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = PANEL_COLOR
	panel_material.metallic = 0.45
	panel_material.roughness = 0.45

	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = FRAME_COLOR
	frame_material.metallic = 0.65
	frame_material.roughness = 0.35

	var light_material := StandardMaterial3D.new()
	light_material.albedo_color = LIGHT_COLOR
	light_material.emission_enabled = true
	light_material.emission = LIGHT_COLOR
	light_material.emission_energy_multiplier = 2.0
	light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Main architectural panel.
	create_box(
		root,
		Vector3.ZERO,
		Vector3(10.8 * plan_scale.x, 1.15, 0.24),
		panel_material
	)

	# Metallic upper and lower edges.
	for y in [-0.575, 0.575]:
		create_box(
			root,
			Vector3(0, y, -0.02),
			Vector3(10.85 * plan_scale.x, 0.055, 0.28),
			frame_material
		)

	# Continuous illuminated strip.
	create_box(
		root,
		Vector3(0, -0.48, -0.135),
		Vector3(10.4 * plan_scale.x, 0.035, 0.025),
		light_material
	)

	create_lettering(root, light_material)

	# Shared indirect facade illumination.
	for x in [-2.2, 2.2]:
		var light := OmniLight3D.new()
		light.position = Vector3(x, 0.05, -0.48)
		light.light_color = LIGHT_COLOR
		light.light_energy = 0.65
		light.omni_range = 2.8
		light.shadow_enabled = false
		root.add_child(light)

	print("[BankFacade] Illuminated signage generated.")


func create_lettering(
	root: Node3D,
	material: StandardMaterial3D
) -> void:
	var letters := ["B", "A", "N", "C", "O"]

	for index in range(letters.size()):
		var mesh := TextMesh.new()
		mesh.text = letters[index]
		mesh.font_size = 96
		mesh.pixel_size = 0.008
		mesh.depth = 0.065
		mesh.material = material

		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.position = Vector3(
			(2.0 - float(index)) * 0.85,
			0.05,
			-0.19
		)
		visual.rotation.y = PI
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		root.add_child(visual)


func create_box(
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
