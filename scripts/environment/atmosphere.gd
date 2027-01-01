extends WorldEnvironment

signal daylight_changed(value: float)
signal world_time_advanced(seconds: float)

@export var cycle_duration: float = 86400.0
@export var current_hour: float = 23.0
@export var time_paused: bool = false

var daylight: float = 1.0

var natural_colors_enabled := (
	"--preview-natural-colors" in OS.get_cmdline_user_args()
)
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

	if "--disable-clouds" not in OS.get_cmdline_user_args():
		create_cloud_system()

	if "--disable-contact-shadows" not in OS.get_cmdline_user_args():
		var shadow_manager := preload(
			"res://scripts/environment/effects/contact_shadow_manager.gd"
		).new()

		shadow_manager.name = "ContactShadowManager"
		add_child(shadow_manager)

	var window_activity := preload(
		"res://scripts/environment/window_activity.gd"
	).new()

	window_activity.name = "WindowActivity"
	window_activity.atmosphere = self
	add_child(window_activity)

	print("[Atmosphere] Day/night cycle initialized")

	# When City yields, its shared window material is created later.
	var city := get_node_or_null("../City")
	if city != null and not bool(city.get("startup_generation_complete")):
		await city.call("wait_for_startup_generation")
		find_glass_material()
		window_activity.apply_bits(0)
		update_atmosphere()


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


	env.fog_enabled = false
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 185.0
	env.fog_depth_curve = 1.30
	env.fog_density = 0.0
	env.fog_light_color = Color("#2b394e")
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = false

	# Low altitude atmospheric fog
	env.fog_enabled = false
	env.fog_height = 3.2
	env.fog_height_density = 0.0
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = false

	if "--preview-night-balanced" in OS.get_cmdline_user_args():
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.12
		env.adjustment_contrast = 1.10
		env.adjustment_saturation = 0.95
	elif "--preview-night-cinema" in OS.get_cmdline_user_args():
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.12
		env.adjustment_contrast = 1.13
		env.adjustment_saturation = 0.92
	elif "--preview-night-contrast" in OS.get_cmdline_user_args():
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.06
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 0.98

	environment = env


func create_moon_light() -> void:
	moon = DirectionalLight3D.new()
	moon.name = "MoonLight"

	moon.light_color = visual_color("#c5cedd", "#cbd0d8")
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
	update_street_fog(_delta)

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

	var zenith := visual_color("#080f25", "#0c1426").lerp(
		visual_color("#4387c5", "#5189b8"),
		daylight
	)

	var horizon := visual_color("#202b42", "#252e3e").lerp(
		visual_color("#b8d7ed", "#bed3e2"),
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

	if "--disable-light-culling" not in OS.get_cmdline_user_args():
		sun.visible = sun.light_energy > 0.0
		moon.visible = moon.light_energy > 0.0

	environment.ambient_light_color = (
		visual_color("#a5aab5", "#b0b0b5").lerp(
			visual_color("#dce9ff", "#e1e7ef"),
			daylight
		)
	)

	environment.ambient_light_energy = lerpf(
		0.24,
		0.65,
		daylight
	)

	environment.fog_light_color = (
		Color("#2b394e").lerp(
			Color("#9eb7c9"),
			daylight
		)
	)

	refresh_street_fog()

	# Residential window daylight synchronization
	preload(
		"res://assets/materials/environment/residential_window_lighting.tres"
	).set_shader_parameter("daylight", daylight)

	# Residential indirect lighting synchronization
	preload(
		"res://assets/materials/environment/residential_window_spill.tres"
	).set_shader_parameter("daylight", daylight)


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


# ==============================================
# CINEMATIC STREET ATMOSPHERE
# ==============================================

const STREET_FOG_INTERVAL := 0.10

const STREET_FOG_TRANSITION := 0.90

var street_fog_elapsed := 0.0

var last_fog_weight := -1.0

var last_fog_daylight := -1.0


func update_street_fog(delta: float) -> void:

	street_fog_elapsed += delta

	if street_fog_elapsed < STREET_FOG_INTERVAL:
		return

	street_fog_elapsed = 0.0

	refresh_street_fog()


func refresh_street_fog() -> void:

	if "--disable-street-fog" in OS.get_cmdline_user_args():
		return

	if environment == null:
		return

	var camera := get_viewport().get_camera_3d()

	var drone := get_node_or_null(
		"../Drone"
	) as Node3D

	var weight := 0.0

	if camera != null and drone != null:

		var tps := get_node_or_null(
			"../Camera"
		)

		var fpv := drone.get_node_or_null(
			"FPVCamera"
		)

		var drone_view := (
			camera == tps or camera == fpv
		)

		if drone_view and drone.is_visible_in_tree():

			var altitude := maxf(
				drone.global_position.y,
				0.0
			)

			weight = smoothstep(
				10.0,
				35.0,
				altitude
			)

	if (
		absf(weight - last_fog_weight) < 0.001
		and absf(daylight - last_fog_daylight) < 0.001
	):
		return

	last_fog_weight = weight

	last_fog_daylight = daylight

	environment.fog_enabled = weight > 0.001

	environment.fog_density = lerpf(
		0.32, 0.18, daylight
	) * weight

	environment.fog_height_density = 0.0

	environment.fog_sky_affect = 0.0

	environment.volumetric_fog_enabled = false


# Optional natural color palette.
func visual_color(original: String, natural: String) -> Color:
	if natural_colors_enabled:
		return Color(natural)

	return Color(original)
