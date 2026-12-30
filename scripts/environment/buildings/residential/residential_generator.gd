extends RefCounted

const Layout = preload(
	"res://scripts/environment/buildings/residential/residential_layout.gd"
)


func create_plan(
	style: int,
	width: float,
	height: float,
	depth: float
) -> Array[Dictionary]:

	var volumes: Array[Dictionary] = []

	match style:
		Layout.Style.CONTEMPORARY:
			volumes.append(volume(
				Vector3(-width * 0.15, 0, 0),
				Vector3(width * 0.7, height, depth)
			))

			volumes.append(volume(
				Vector3(width * 0.35, 0, depth * 0.1),
				Vector3(width * 0.3, height * 0.75, depth * 0.8)
			))

		Layout.Style.TRADITIONAL:
			volumes.append(volume(
				Vector3.ZERO,
				Vector3(width, height * 0.85, depth * 0.8)
			))

		Layout.Style.SHED_ROOF:
			volumes.append(volume(
				Vector3.ZERO,
				Vector3(width * 0.9, height * 0.85, depth)
			))

		Layout.Style.TWO_STORY:
			var floor_height := clampf(height, 2.8, 3.4)

			volumes.append(volume(
				Vector3.ZERO,
				Vector3(width, floor_height, depth)
			))

			volumes.append(volume(
				Vector3(0, floor_height, depth * 0.1),
				Vector3(width * 0.85, floor_height, depth * 0.8)
			))

		Layout.Style.SIMPLE:
			volumes.append(volume(
				Vector3.ZERO,
				Vector3(width * 0.8, height * 0.8, depth * 0.85)
			))

		Layout.Style.L_SHAPED:
			volumes.append(volume(
				Vector3(-width * 0.2, 0, 0),
				Vector3(width * 0.6, height, depth)
			))

			volumes.append(volume(
				Vector3(width * 0.3, 0, depth * 0.25),
				Vector3(width * 0.4, height * 0.9, depth * 0.5)
			))

	return volumes


func volume(
	offset: Vector3,
	size_value: Vector3
) -> Dictionary:
	return {
		"offset": offset,
		"size": size_value
	}
