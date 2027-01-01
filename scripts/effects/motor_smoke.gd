extends CPUParticles3D

# Read-only severity for the motor audio layer; same value as the smoke.
var damage_severity: float = 0.0

func _ready() -> void:
	emitting = false
	amount = 24
	lifetime = 1.8
	local_coords = false

	direction = Vector3.UP
	spread = 25.0

	gravity = Vector3(0, 0.4, 0)

	initial_velocity_min = 0.3
	initial_velocity_max = 1.2

	scale_amount_min = 0.5
	scale_amount_max = 1.8

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([
		0.0, 0.3, 1.0
	])

	gradient.colors = PackedColorArray([
		Color(0.18, 0.18, 0.18, 0.65),
		Color(0.28, 0.28, 0.28, 0.4),
		Color(0.4, 0.4, 0.4, 0.0)
	])

	color_ramp = gradient

	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.2))
	growth.add_point(Vector2(1, 1.0))
	scale_amount_curve = growth

	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.135, 0.135)

	var texture_gradient := Gradient.new()
	texture_gradient.colors = PackedColorArray([
		Color.WHITE,
		Color(1, 1, 1, 0)
	])

	var texture := GradientTexture2D.new()
	texture.gradient = texture_gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)

	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture

	smoke_mesh.material = material
	mesh = smoke_mesh

func update_health(health: float) -> void:
	var severity := clampf(
		(50.0 - health) / 50.0,
		0.0,
		1.0
	)

	damage_severity = severity
	emitting = severity > 0.0

	speed_scale = lerpf(
		0.5, 1.5, severity
	)

	scale_amount_min = lerpf(
		0.3, 0.8, severity
	)

	scale_amount_max = lerpf(
		0.8, 2.5, severity
	)

	initial_velocity_max = lerpf(
		0.25, 0.8, severity
	)
