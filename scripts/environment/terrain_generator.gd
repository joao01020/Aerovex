extends Node3D

@export var terrain_size: float = 500.0
@export var resolution: int = 125
@export var terrain_seed: int = 2026

var noise := FastNoiseLite.new()


func _ready() -> void:
	noise.seed = terrain_seed
	noise.frequency = 0.012
	noise.fractal_octaves = 3

	generate_terrain()


func get_height(x: float, z: float) -> float:
	var hills := 0.0

	hills += hill(x, z, 155.0, -140.0, 40.0, 65.0)
	hills += hill(x, z, -160.0, 140.0, 24.0, 70.0)
	hills += hill(x, z, 170.0, 160.0, 18.0, 55.0)

	var irregularity := noise.get_noise_2d(x, z) * 5.0

	var adjusted_z := z

	if z < 0.0:
		adjusted_z = minf(0.0, z + 12.0)

	var distance_from_city := maxf(absf(x), absf(adjusted_z))
	var blend := smoothstep(90.0, 140.0, distance_from_city)

	return (hills + irregularity) * blend


func hill(
	x: float,
	z: float,
	center_x: float,
	center_z: float,
	height: float,
	radius: float
) -> float:
	var dx := x - center_x
	var dz := z - center_z
	var distance_squared := dx * dx + dz * dz

	return height * exp(
		-distance_squared / (2.0 * radius * radius)
	)


func terrain_color(height: float) -> Color:
	var low := Color("#65764d")
	var high := Color("#8b8d76")

	return low.lerp(
		high,
		clampf(height / 40.0, 0.0, 1.0)
	)


func generate_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step := terrain_size / float(resolution)
	var half := terrain_size / 2.0

	for z in range(resolution + 1):
		for x in range(resolution + 1):
			var px := float(x) * step - half
			var pz := float(z) * step - half
			var height := get_height(px, pz)

			surface.set_uv(Vector2(px / 90.0, pz / 90.0))
			surface.add_vertex(Vector3(px, height, pz))

	var stride := resolution + 1

	for z in range(resolution):
		for x in range(resolution):
			var a := z * stride + x
			var b := a + 1
			var c := a + stride
			var d := c + 1

			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(c)

			surface.add_index(b)
			surface.add_index(d)
			surface.add_index(c)

	surface.generate_normals()

	var mesh := surface.commit()

	var material := preload("res://assets/materials/environment/terrain.tres")

	var visual := MeshInstance3D.new()
	visual.name = "TerrainMesh"
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	add_child(visual)

	visual.create_trimesh_collision()

	print("[Terrain] Size: ", terrain_size, " meters")
	print("[Terrain] Triangles: ", resolution * resolution * 2)
