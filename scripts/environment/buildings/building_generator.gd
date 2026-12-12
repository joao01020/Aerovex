extends RefCounted

const CommercialComplex = preload(
    "res://scripts/environment/buildings/commercial/commercial_complex.gd"
)

const CommercialTower = preload(
    "res://scripts/environment/buildings/commercial/commercial_tower.gd"
)

const CarDealership = preload(
    "res://scripts/environment/buildings/commercial/car_dealership.gd"
)

var city: Node3D

var rng := RandomNumberGenerator.new()

const GLASS := Color("#385466")
const FRAME := Color("#a5adb2")
const DARK := Color("#363d43")
const CONCRETE := Color("#b4b3ad")


func _init(owner: Node3D, seed_value: int) -> void:
	city = owner
	rng.seed = seed_value


func generate(
	origin: Vector3,
	min_height: float,
	max_height: float
) -> void:
	var style := rng.randi_range(0, 2)
	var width := rng.randf_range(8.5, 10.5)
	var depth := rng.randf_range(8.5, 10.5)

	var floors := maxi(
		3,
		floori(
			rng.randf_range(min_height, max_height) / 3.0
		)
	)

	if origin == CommercialComplex.POSITION:
		consume_replaced_building_rng(style, floors)
		CommercialComplex.new().generate(city, origin)
		return

	if CommercialTower.TOWERS.has(origin):
		consume_replaced_building_rng(style, floors)
		CommercialTower.new(city).generate(origin)
		return

	if origin.is_equal_approx(Vector3(-29.5, 0, -6.5)):
		city.call(
			"create_atm",
			origin + Vector3(width * 0.5 + 0.28, 0.2, -depth * 0.25),
			PI / 2.0
		)

	match style:
		0:
			create_modern(origin, width, depth, floors)
		1:
			create_traditional(origin, width, depth, floors)
		2:
			create_stepped(origin, width, depth, floors)


func create_modern(
	origin: Vector3,
	width: float,
	depth: float,
	floors: int
) -> void:
	var height := float(floors) * 3.0
	var color := Color("#697f8b")

	concrete_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(width, height, depth),
		color
	)

	for floor_index in range(1, floors):
		var y := float(floor_index) * 3.0 + 1.7

		create_glass_floor(
			origin,
			width,
			depth,
			y,
			2.55
		)

		create_floor_band(
			origin,
			width,
			depth,
			float(floor_index) * 3.0 + 0.2,
			FRAME
		)

	create_entrance(origin, width, depth, true)
	create_rooftop(origin, width, depth, height)


func create_traditional(
	origin: Vector3,
	width: float,
	depth: float,
	floors: int
) -> void:
	var height := float(floors) * 3.0

	var palette: Array[Color] = [
		Color("#b6b1a6"),
		Color("#a59b8d"),
		Color("#c6c3bb"),
		Color("#969b9e")
	]

	var color := palette[
		rng.randi_range(0, palette.size() - 1)
	]

	concrete_box(
		origin + Vector3(0, height / 2.0 + 0.2, 0),
		Vector3(width, height, depth),
		color
	)

	for floor_index in range(1, floors):
		var y := float(floor_index) * 3.0 + 1.7

		create_window_floor(
			origin,
			width,
			depth,
			y
		)

		create_floor_band(
			origin,
			width,
			depth,
			float(floor_index) * 3.0 + 0.2,
			color.lightened(0.12)
		)

	create_entrance(origin, width, depth)
	create_rooftop(origin, width, depth, height)


func create_stepped(
	origin: Vector3,
	width: float,
	depth: float,
	floors: int
) -> void:
	var lower_floors := maxi(2, floors / 2)
	var upper_floors := floors - lower_floors

	var lower_height := float(lower_floors) * 3.0
	var upper_height := float(upper_floors) * 3.0

	var upper_width := width * 0.72
	var upper_depth := depth * 0.72

	var dealership := (
		origin == CarDealership.FRONT_POSITION
		or origin == CarDealership.REAR_POSITION
	)

	if dealership:
		concrete_box(
			origin + Vector3(0, (lower_height + 3.0) / 2.0 + 0.2, 0),
			Vector3(width, lower_height - 3.0, depth),
			CONCRETE
		)

		if origin == CarDealership.FRONT_POSITION:
			CarDealership.new().generate(city)
	else:
		concrete_box(
			origin + Vector3(0, lower_height / 2.0 + 0.2, 0),
			Vector3(width, lower_height, depth),
			CONCRETE
		)

	var upper_origin := origin + Vector3(
		0,
		lower_height,
		0
	)

	concrete_box(
		upper_origin + Vector3(0, upper_height / 2.0 + 0.2, 0),
		Vector3(upper_width, upper_height, upper_depth),
		Color("#89969d")
	)

	for floor_index in range(1, lower_floors):
		create_window_floor(
			origin,
			width,
			depth,
			float(floor_index) * 3.0 + 1.7
		)

	for floor_index in range(upper_floors):
		create_glass_floor(
			upper_origin,
			upper_width,
			upper_depth,
			float(floor_index) * 3.0 + 1.7,
			2.4
		)

	create_parapet(origin, width, depth, lower_height)

	if not dealership:
		create_entrance(origin, width, depth)

	create_rooftop(
		upper_origin,
		upper_width,
		upper_depth,
		upper_height
	)


func create_glass_floor(
	origin: Vector3,
	width: float,
	depth: float,
	y: float,
	glass_height: float
) -> void:

	for side in [-1.0, 1.0]:
		box(
			origin + Vector3(0, y, side * (depth / 2.0 + 0.035)),
			Vector3(width * 0.94, glass_height, 0.06),
			GLASS
		)

		box(
			origin + Vector3(side * (width / 2.0 + 0.035), y, 0),
			Vector3(0.06, glass_height, depth * 0.94),
			GLASS
		)

		for column in range(1, 6):
			var x := (float(column) / 6.0 - 0.5) * width
			var z := (float(column) / 6.0 - 0.5) * depth

			box(
				origin + Vector3(x, y, side * (depth / 2.0 + 0.08)),
				Vector3(0.07, glass_height, 0.08),
				FRAME
			)

			box(
				origin + Vector3(side * (width / 2.0 + 0.08), y, z),
				Vector3(0.08, glass_height, 0.07),
				FRAME
			)


func create_window_floor(
	origin: Vector3,
	width: float,
	depth: float,
	y: float
) -> void:
	for side in [-1.0, 1.0]:
		for column in range(4):
			var x := (float(column) - 1.5) * width / 4.5
			var z := (float(column) - 1.5) * depth / 4.5

			var glass_color := GLASS.lightened(
				rng.randf_range(0.0, 0.15)
			)

			box(
				origin + Vector3(x, y, side * (depth / 2.0 + 0.035)),
				Vector3(1.45, 1.65, 0.06),
				FRAME
			)

			box(
				origin + Vector3(x, y, side * (depth / 2.0 + 0.08)),
				Vector3(1.29, 1.49, 0.06),
				glass_color
			)

			box(
				origin + Vector3(side * (width / 2.0 + 0.035), y, z),
				Vector3(0.06, 1.65, 1.45),
				FRAME
			)

			box(
				origin + Vector3(side * (width / 2.0 + 0.08), y, z),
				Vector3(0.06, 1.49, 1.29),
				glass_color
			)


func create_floor_band(
	origin: Vector3,
	width: float,
	depth: float,
	y: float,
	color: Color
) -> void:
	box(
		origin + Vector3(0, y, 0),
		Vector3(width + 0.28, 0.18, depth + 0.28),
		color
	)


func create_entrance(
	origin: Vector3,
	width: float,
	depth: float,
	use_facade_panels: bool = false
) -> void:
	var front := -depth / 2.0

	# Ground floor facade.
	if use_facade_panels:
		city.call(
			"create_facade_panels",
			origin + Vector3(0, 1.7, front - 0.05),
			Vector3(width * 0.85, 2.8, 0.1),
			Color.WHITE
		)
	else:
		box(
			origin + Vector3(0, 1.7, front - 0.05),
			Vector3(width * 0.85, 2.8, 0.1),
			DARK
		)

	for side in [-1.0, 1.0]:
		box(
			origin + Vector3(side * width * 0.25, 1.7, front - 0.12),
			Vector3(width * 0.30, 2.4, 0.08),
			GLASS
		)

	# Detailed commercial entrance.
	preload(
		"res://scripts/environment/buildings/commercial/entrance_details.gd"
	).create(city, origin, width, front)

	# Canopy.
	box(
		origin + Vector3(0, 3.2, front - 0.55),
		Vector3(width * 0.85, 0.25, 1.2),
		CONCRETE,
		true
	)


func create_parapet(
	origin: Vector3,
	width: float,
	depth: float,
	height: float
) -> void:
	var y := height + 0.5

	for side in [-1.0, 1.0]:
		box(
			origin + Vector3(0, y, side * (depth / 2.0 - 0.09)),
			Vector3(width, 0.6, 0.18),
			CONCRETE,
			true
		)

		box(
			origin + Vector3(side * (width / 2.0 - 0.09), y, 0),
			Vector3(0.18, 0.6, depth - 0.36),
			CONCRETE,
			true
		)


func create_rooftop(
	origin: Vector3,
	width: float,
	depth: float,
	height: float
) -> void:
	create_parapet(origin, width, depth, height)

	# Elevator machine room.
	box(
		origin + Vector3(-width * 0.18, height + 1.2, 0),
		Vector3(2.0, 2.0, 2.2),
		CONCRETE,
		true
	)

	# Air conditioning units.
	for i in range(2):
		var z := (float(i) - 0.5) * 1.5

		box(
			origin + Vector3(width * 0.22, height + 0.65, z),
			Vector3(1.2, 0.9, 1.1),
			Color("#858e93"),
			true
		)

		for vent in range(5):
			box(
				origin + Vector3(
					width * 0.22,
					height + 1.12,
					z + (float(vent) - 2.0) * 0.15
				),
				Vector3(0.85, 0.04, 0.07),
				DARK
			)

	# Rooftop antenna.
	if rng.randf() > 0.5:
		city.call(
			"register_rooftop_antenna",
			origin + Vector3(-width * 0.18, height + 3.2, 0),
			FRAME
		)


func box(
	position_value: Vector3,
	size_value: Vector3,
	color: Color,
	collision: bool = false
) -> void:
	if color == GLASS or (
		color.b > color.r * 1.25
		and color.b > color.g * 1.1
		and not collision
	):
		city.call(
			"create_glass",
			position_value,
			size_value,
			color
		)
		return

	city.call(
		"create_box",
		position_value,
		size_value,
		color,
		collision
	)


func concrete_box(
	position_value: Vector3,
	size_value: Vector3,
	color: Color
) -> void:
	city.call(
		"create_building_concrete",
		position_value,
		size_value,
		color
	)


func skip_building(min_height: float, max_height: float) -> void:
	var style := rng.randi_range(0, 2)
	rng.randf_range(8.5, 10.5)
	rng.randf_range(8.5, 10.5)

	var floors := maxi(
		3,
		floori(rng.randf_range(min_height, max_height) / 3.0)
	)

	consume_replaced_building_rng(style, floors)


func consume_replaced_building_rng(
	style: int,
	floors: int
) -> void:
	match style:
		1:
			# Traditional facade color.
			rng.randi_range(0, 3)

			# Sixteen window color variations per floor.
			# One random value is shared by two facade windows.
			for i in range((floors - 1) * 8):
				rng.randf_range(0.0, 0.15)

		2:
			var lower_floors := maxi(2, floors / 2)

			for i in range((lower_floors - 1) * 8):
				rng.randf_range(0.0, 0.15)

	# Original rooftop antenna selection.
	rng.randf()
