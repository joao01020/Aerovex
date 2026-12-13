shader_type spatial;
render_mode unshaded;

uniform vec4 glass_color : source_color =
	vec4(0.12, 0.24, 0.32, 1.0);

uniform vec4 sky_color : source_color =
	vec4(0.32, 0.55, 0.78, 1.0);

uniform vec4 horizon_color : source_color =
	vec4(0.72, 0.79, 0.85, 1.0);

uniform float reflection_strength : hint_range(0.0, 1.0) = 0.75;
uniform float cloud_strength : hint_range(0.0, 1.0) = 0.35;

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

float noise(vec2 p) {
    return texture(cloud_noise, p / 16.0).r;
}

uniform float daylight : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 view_direction = normalize(VIEW);

	vec3 reflection_view = reflect(
		-view_direction,
		normal
	);

	vec3 reflection_world = normalize(
		mat3(INV_VIEW_MATRIX) * reflection_view
	);

	float elevation = clamp(
		reflection_world.y,
		0.0,
		1.0
	);

	vec3 sky = mix(
		horizon_color.rgb,
		sky_color.rgb,
		pow(elevation, 0.6)
	);

	vec2 cloud_uv = reflection_world.xz /
		max(reflection_world.y + 0.35, 0.15);

	float clouds = noise(cloud_uv * 3.0) * 0.65;
	clouds += noise(cloud_uv * 7.0) * 0.35;

	clouds = smoothstep(0.48, 0.75, clouds);
	clouds *= smoothstep(0.0, 0.2, reflection_world.y);

	sky = mix(
		sky,
		vec3(0.92, 0.95, 0.98),
		clouds * cloud_strength * daylight
	);

	vec3 ground = vec3(0.17, 0.21, 0.23)
		* mix(0.12, 1.0, daylight);

	vec3 reflected_color = mix(
		ground,
		sky,
		smoothstep(-0.15, 0.1, reflection_world.y)
	);

	float fresnel = pow(
		1.0 - clamp(dot(normal, view_direction), 0.0, 1.0),
		3.0
	);

	float reflection = clamp(
		reflection_strength * (0.35 + fresnel * 0.65),
		0.0,
		1.0
	);

	ALBEDO = mix(
		glass_color.rgb * COLOR.rgb
			* mix(0.12, 1.0, daylight),
		reflected_color,
		reflection
	);
}
