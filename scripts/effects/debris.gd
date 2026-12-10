extends RigidBody3D

func initialize(
	source: MeshInstance3D,
	inherited_velocity: Vector3
) -> void:
	mass = 0.025
	gravity_scale = 1.0
	continuous_cd = true

	var visual := MeshInstance3D.new()
	visual.mesh = source.mesh
	visual.material_override = source.material_override

	add_child(visual)

	var source_transform := source.global_transform

	global_transform = Transform3D(
		source_transform.basis.orthonormalized(),
		source_transform.origin
	)

	visual.scale = source_transform.basis.get_scale()

	var dimensions := source.mesh.get_aabb().size
	dimensions *= visual.scale.abs()

	var shape := BoxShape3D.new()
	shape.size = dimensions

	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	linear_velocity = inherited_velocity + Vector3(
		randf_range(-3.0, 3.0),
		randf_range(1.0, 4.0),
		randf_range(-3.0, 3.0)
	)

	angular_velocity = Vector3(
		randf_range(-15.0, 15.0),
		randf_range(-15.0, 15.0),
		randf_range(-15.0, 15.0)
	)

	await get_tree().create_timer(15.0).timeout
	queue_free()
