extends Node3D

const SubstationLayout = preload(
	"res://scripts/environment/infrastructure/substation_layout.gd"
)

var substation_height: float = 0.0

const RoadLayout = preload(
	"res://scripts/environment/infrastructure/road_layout.gd"
)

var road_paths: Array[PackedVector3Array] = []

const RiverLayout = preload(
	"res://scripts/environment/infrastructure/river_layout.gd"
)

@export var terrain_size: float = 500.0
@export var resolution: int = 125
@export var terrain_seed: int = 2026

var noise := FastNoiseLite.new()


func _ready() -> void:
	noise.seed = terrain_seed
	noise.frequency = 0.012
	noise.fractal_octaves = 3

	for index in range(RoadLayout.ROUTES.size()):
		road_paths.append(
			RoadLayout.create_curve(index).get_baked_points()
		)

	substation_height = get_base_height(
		SubstationLayout.CENTER.x,
		SubstationLayout.CENTER.z
	)

	generate_terrain()


func get_base_height(x: float, z: float) -> float:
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

	var original_height := (hills + irregularity) * blend

	return RiverLayout.shape_height(x, z, original_height)


func get_height(x: float, z: float) -> float:
	var height := SubstationLayout.shape_height(
		x,
		z,
		get_base_height(x, z),
		substation_height
	)

	if x > -86.0:
		return height

	var position := Vector2(x, z)

	for route_index in range(road_paths.size()):
		var points := road_paths[route_index]
		var nearest_distance := INF
		var nearest_point := Vector2.ZERO
		var nearest_progress := 0.0
		var progress := 0.0

		for i in range(points.size() - 1):
			var a := Vector2(points[i].x, points[i].z)
			var b := Vector2(points[i + 1].x, points[i + 1].z)
			var segment := b - a
			var length := segment.length()

			if length < 0.001:
				continue

			var t := clampf(
				(position - a).dot(segment) / segment.length_squared(),
				0.0,
				1.0
			)

			var closest := a + segment * t
			var distance := position.distance_to(closest)

			if distance < nearest_distance:
				nearest_distance = distance
				nearest_point = closest
				nearest_progress = progress + length * t

			progress += length

		if nearest_distance > 13.0:
			continue

		var road_height := get_base_height(
			nearest_point.x,
			nearest_point.y
		)

		if route_index == 1:
			var elevation := RoadLayout.viaduct_height(
				nearest_progress
			)

			if elevation > 2.0:
				continue

		var influence := 1.0 - smoothstep(
			8.0,
			13.0,
			nearest_distance
		)

		height = lerpf(
			height,
			road_height - 0.45,
			influence
		)

	return height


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
