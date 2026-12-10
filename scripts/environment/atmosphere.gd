extends WorldEnvironment

func _ready() -> void:
	var sky_material := ProceduralSkyMaterial.new()

	sky_material.sky_top_color = Color("#4387c5")
	sky_material.sky_horizon_color = Color("#b8d7ed")
	sky_material.ground_bottom_color = Color("#777f85")
	sky_material.ground_horizon_color = Color("#b8c4cc")

	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce9ff")
	env.ambient_light_energy = 0.65

	environment = env
