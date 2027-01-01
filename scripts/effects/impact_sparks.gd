extends CPUParticles3D

var compact_drone_profile: bool = false

func _ready() -> void:
	one_shot = true
	emitting = false
	lifetime = 0.45
	explosiveness = 1.0
	spread = 75.0

	gravity = Vector3(0, -9.8, 0)

	initial_velocity_min = 3.0
	initial_velocity_max = 12.0

	scale_amount_min = 0.3
	scale_amount_max = 1.0

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.025, 0.025, 0.12)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#ffb52e")
	material.emission_enabled = true
	material.emission = Color("#ff7518")
	material.emission_energy_multiplier = 4.0

	spark_mesh.material = material
	mesh = spark_mesh

func configure_compact_drone() -> void:
	compact_drone_profile = true
	lifetime = 0.30
	initial_velocity_min = 1.0

	var spark_mesh := mesh as BoxMesh
	if spark_mesh != null:
		spark_mesh.size *= 0.35

		var material := spark_mesh.material as StandardMaterial3D
		if material != null:
			material.emission_energy_multiplier = 2.5


func burst(intensity: float) -> void:
	amount = clampi(int(intensity * 12.0), 12, 180)

	initial_velocity_max = clampf(
		intensity * 1.5, 4.0, 25.0
	)

	if compact_drone_profile:
		amount = clampi(int(intensity * 4.0), 5, 60)
		initial_velocity_max = clampf(
			intensity * 0.5, 1.5, 8.0
		)

	restart()
	emitting = true

	await get_tree().create_timer(1.0).timeout
	queue_free()
