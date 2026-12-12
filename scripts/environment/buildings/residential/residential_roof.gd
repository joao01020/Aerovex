extends RefCounted

enum Type {
	FLAT,
	SHED,
	GABLE,
	HIP
}

const OVERHANG := 0.30
const THICKNESS := 0.18


func create_mesh(
	roof_type: int,
	width: float,
	depth: float,
	pitch: float
) -> ArrayMesh:

	var x := width * 0.5 + OVERHANG
	var z := depth * 0.5 + OVERHANG
	var rise := x * tan(deg_to_rad(pitch))

	var a := Vector3(-x, 0, -z)
	var b := Vector3(x, 0, -z)
	var c := Vector3(x, 0, z)
	var d := Vector3(-x, 0, z)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	match roof_type:
		Type.FLAT:
			add_panel(surface, [a, b, c, d])

		Type.SHED:
			b.y = rise * 2.0
			c.y = rise * 2.0
			add_panel(surface, [a, b, c, d])

		Type.GABLE:
			var front := Vector3(0, rise, -z)
			var back := Vector3(0, rise, z)

			add_panel(surface, [a, front, back, d])
			add_panel(surface, [front, b, c, back])

		Type.HIP:
			if x > z:
				var rotated_mesh := create_mesh(
					Type.HIP, depth, width, pitch
				)
				var rotated_surface := SurfaceTool.new()
				rotated_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				rotated_surface.append_from(
					rotated_mesh,
					0,
					Transform3D(
						Basis(Vector3.UP, PI / 2.0),
						Vector3.ZERO
					)
				)
				return rotated_surface.commit()

			var ridge := maxf(z - x, 0.0)
			var front := Vector3(0, rise, -ridge)
			var back := Vector3(0, rise, ridge)

			if ridge > 0.001:
				add_panel(surface, [a, front, back, d])
				add_panel(surface, [front, b, c, back])
			else:
				add_panel(surface, [a, front, d])
				add_panel(surface, [front, b, c])

			add_panel(surface, [a, b, front])
			add_panel(surface, [d, back, c])

	surface.generate_normals()

	return surface.commit()


func add_panel(
	surface: SurfaceTool,
	points: Array
) -> void:

	var normal: Vector3 = (points[1] - points[0]).cross(
		points[2] - points[0]
	)

	if normal.y > 0.0:
		points.reverse()

	var lower: Array[Vector3] = []

	for point in points:
		lower.append(point - Vector3.UP * THICKNESS)

	for i in range(1, points.size() - 1):
		add_triangle(
			surface,
			points[0],
			points[i],
			points[i + 1]
		)

		add_triangle(
			surface,
			lower[0],
			lower[i + 1],
			lower[i]
		)

	for i in range(points.size()):
		var j := (i + 1) % points.size()

		add_triangle(
			surface,
			points[i],
			lower[i],
			lower[j]
		)

		add_triangle(
			surface,
			points[i],
			lower[j],
			points[j]
		)


func add_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3
) -> void:

	var normal := (b - a).cross(c - a).normalized()

	for point in [a, b, c]:
		var uv := Vector2(point.x, point.z)

		if absf(normal.y) < 0.1:
			uv = Vector2(point.x + point.z, point.y)

		surface.set_uv(uv / 9.0)
		surface.add_vertex(point)


func create_wall_extension(
	roof_type: int,
	width: float,
	depth: float,
	pitch: float
) -> ArrayMesh:

	var x := width * 0.5
	var z := depth * 0.5
	var slope := tan(deg_to_rad(pitch))
	var rise := (x + OVERHANG) * slope

	var a := Vector3(-x, 0, -z)
	var b := Vector3(x, 0, -z)
	var c := Vector3(x, 0, z)
	var d := Vector3(-x, 0, z)

	var points := PackedVector3Array([a, b, c, d])

	match roof_type:
		Type.SHED:
			var low := OVERHANG * slope
			var high := (width + OVERHANG) * slope

			points.append(a + Vector3.UP * low)
			points.append(d + Vector3.UP * low)
			points.append(b + Vector3.UP * high)
			points.append(c + Vector3.UP * high)

		Type.GABLE:
			var edge := OVERHANG * slope

			for point in [a, b, c, d]:
				points.append(point + Vector3.UP * edge)

			points.append(Vector3(0, rise, -z))
			points.append(Vector3(0, rise, z))

		Type.HIP:
			var edge := OVERHANG * slope

			for point in [a, b, c, d]:
				points.append(point + Vector3.UP * edge)

			var short_half := minf(x, z)
			var ridge_height := (
				short_half + OVERHANG
			) * slope

			if z >= x:
				var ridge := z - x
				points.append(Vector3(0, ridge_height, -ridge))
				points.append(Vector3(0, ridge_height, ridge))
			else:
				var ridge := x - z
				points.append(Vector3(-ridge, ridge_height, 0))
				points.append(Vector3(ridge, ridge_height, 0))

		_:
			return ArrayMesh.new()

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var center := Vector3.ZERO

	for point in points:
		center += point

	center /= float(points.size())

	var planes: Dictionary = {}

	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				var normal := (
					points[j] - points[i]
				).cross(points[k] - points[i])

				if normal.length_squared() < 0.000001:
					continue

				normal = normal.normalized()

				if normal.dot(center - points[i]) > 0:
					normal = -normal

				var distance := normal.dot(points[i])
				var valid := true
				var face := PackedVector3Array()

				for point in points:
					var delta := normal.dot(point) - distance

					if delta > 0.0001:
						valid = false
						break

					if absf(delta) < 0.0001:
						face.append(point)

				if not valid:
					continue

				var key := Vector4(
					normal.x, normal.y, normal.z, distance
				).snapped(Vector4.ONE * 0.001)

				if planes.has(key):
					continue

				planes[key] = true

				var face_center := Vector3.ZERO

				for point in face:
					face_center += point

				face_center /= float(face.size())

				var axis := (face[0] - face_center).normalized()
				var tangent := normal.cross(axis)
				var ordered: Array[Vector3] = []

				for point in face:
					ordered.append(point)

				ordered.sort_custom(
					func(p: Vector3, q: Vector3) -> bool:
						var u := p - face_center
						var v := q - face_center
						return atan2(
							u.dot(tangent), u.dot(axis)
						) < atan2(
							v.dot(tangent), v.dot(axis)
						)
				)

				for index in range(1, ordered.size() - 1):
					for point in [
						ordered[0],
						ordered[index + 1],
						ordered[index]
					]:
						surface.set_normal(normal)
						surface.set_uv(
							Vector2(
								point.x + point.z,
								point.y
							)
						)
						surface.add_vertex(point)

	return surface.commit()


func get_surface_height(
	roof_type: int,
	width: float,
	depth: float,
	pitch: float,
	local_x: float,
	local_z: float
) -> float:

	var x := width * 0.5 + OVERHANG
	var z := depth * 0.5 + OVERHANG
	var slope := tan(deg_to_rad(pitch))

	match roof_type:
		Type.FLAT:
			return 0.70

		Type.SHED:
			return 0.38 + (x + local_x) * slope

		Type.GABLE:
			return 0.38 + (x - absf(local_x)) * slope

		Type.HIP:
			return 0.38 + minf(
				x - absf(local_x),
				z - absf(local_z)
			) * slope

	return 0.70
