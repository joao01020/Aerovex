extends WorldEnvironment

signal daylight_changed(value: float)
signal world_time_advanced(seconds: float)

@export var cycle_duration: float = 86400.0
@export var current_hour: float = 23.0
@export var time_paused: bool = false

var daylight: float = 1.0
var update_timer: float = 0.0
var last_clock_tick: int = 0

var sky_material: ShaderMaterial
var glass_material: ShaderMaterial
var moon: DirectionalLight3D

@onready var sun: DirectionalLight3D = $"../Sun"


func _ready() -> void:
	create_environment()
	create_moon_light()
	find_glass_material()
	update_atmosphere()

	create_cloud_system()

	print("[Atmosphere] Day/night cycle initialized")


func create_environment() -> void:
	sky_material = ShaderMaterial.new()

	sky_material.shader = preload(
		"res://assets/shaders/dynamic_sky.gdshader"
	)

	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	var env := Environment.new()

	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = (
		Environment.AMBIENT_SOURCE_COLOR
	)


	environment = env


func create_moon_light() -> void:
	moon = DirectionalLight3D.new()
	moon.name = "MoonLight"

	moon.light_color = Color("#c5cedd")
	moon.light_energy = 0.22
	moon.shadow_enabled = false

	add_child(moon)

	sun.shadow_enabled = false


func find_glass_material() -> void:
	var city := get_node_or_null("../City")

	if city == null:
		return

	if not city.has_method("get_glass_material"):
		return

	glass_material = (
		city.call("get_glass_material") as ShaderMaterial
	)



func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()

	if last_clock_tick == 0:
		last_clock_tick = now
		return

	var elapsed := float(
		now - last_clock_tick
	) / 1000000.0

	last_clock_tick = now

	if time_paused:
		return

	current_hour = fposmod(
		current_hour + elapsed * 24.0 / cycle_duration,
		24.0
	)

	world_time_advanced.emit(elapsed * 86400.0 / cycle_duration)

	update_timer += elapsed

	if update_timer >= 0.1:
		update_timer = 0.0
		update_atmosphere()


func update_atmosphere() -> void:
	var angle := (
		(current_hour - 6.0) / 24.0
	) * TAU

	var sun_direction := Vector3(
		cos(angle),
		sin(angle),
		-0.25
	).normalized()

	var moon_direction := -sun_direction

	var altitude := sun_direction.y

	daylight = smoothstep(
		-0.12,
		0.18,
		altitude
	)

	var twilight := (
		1.0 - smoothstep(
			0.0,
			0.35,
			absf(altitude)
		)
	)

	var zenith := Color("#080f25").lerp(
		Color("#4387c5"),
		daylight
	)

	var horizon := Color("#202b42").lerp(
		Color("#b8d7ed"),
		daylight
	)

	horizon = horizon.lerp(
		Color("#d98b60"),
		twilight * 0.55
	)

	sky_material.set_shader_parameter(
		"zenith_color", zenith
	)

	sky_material.set_shader_parameter(
		"horizon_color", horizon
	)

	sky_material.set_shader_parameter(
		"sun_direction", sun_direction
	)

	sky_material.set_shader_parameter(
		"moon_direction", moon_direction
	)

	sky_material.set_shader_parameter(
		"daylight", daylight
	)

	sky_material.set_shader_parameter(
		"twilight", twilight
	)

	orient_light(sun, sun_direction)
	orient_light(moon, moon_direction)

	sun.light_energy = smoothstep(
		0.0,
		0.35,
		altitude
	)

	sun.light_color = Color("#fff4df").lerp(
		Color("#ffab65"),
		twilight
	)

	moon.light_energy = (
		(1.0 - daylight) * 0.22
	)

	if "--enable-light-culling" in OS.get_cmdline_user_args():
		sun.visible = sun.light_energy > 0.0
		moon.visible = moon.light_energy > 0.0

	environment.ambient_light_color = (
		Color("#a5aab5").lerp(
			Color("#dce9ff"),
			daylight
		)
	)

	environment.ambient_light_energy = lerpf(
		0.24,
		0.65,
		daylight
	)

	update_glass(zenith, horizon)

	daylight_changed.emit(daylight)


func orient_light(
	light: DirectionalLight3D,
	direction: Vector3
) -> void:
	var up := Vector3.UP

	if absf(direction.dot(up)) > 0.98:
		up = Vector3.FORWARD

	light.look_at(
		light.global_position - direction,
		up
	)


func update_glass(
	zenith: Color,
	horizon: Color
) -> void:
	if glass_material == null:
		return

	glass_material.set_shader_parameter(
		"sky_color", zenith
	)

	glass_material.set_shader_parameter(
		"horizon_color", horizon
	)

	glass_material.set_shader_parameter(
		"daylight", daylight
	)


func get_daylight() -> float:
	return daylight


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_F5:
			current_hour = 6.0

		KEY_F6:
			current_hour = 12.0

		KEY_F7:
			current_hour = 18.0

		KEY_F8:
			current_hour = 0.0

		KEY_F9:
			time_paused = not time_paused

		_:
			return

	update_atmosphere()

	print(
		"[Atmosphere] Hour: ",
		current_hour,
		" | Paused: ",
		time_paused
	)


func get_world_time() -> String:
	var total_seconds := int(floor(
		fposmod(current_hour, 24.0) * 3600.0
	))

	var hours := int(total_seconds / 3600.0)
	var minutes := int(total_seconds / 60.0) % 60
	var seconds := total_seconds % 60

	return "%02d:%02d:%02d" % [hours, minutes, seconds]


func create_cloud_system() -> void:
	var cloud_system = preload(
		"res://scripts/environment/clouds/cloud_generator.gd"
	).new()

	cloud_system.name = "CloudSystem"
	add_child(cloud_system)
