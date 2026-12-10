shader_type sky;

uniform vec4 zenith_color : source_color =
	vec4(0.25, 0.50, 0.75, 1.0);

uniform vec4 horizon_color : source_color =
	vec4(0.65, 0.80, 0.92, 1.0);

uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);

uniform float daylight = 1.0;
uniform float twilight = 0.0;

float hash(vec2 p) {
	return fract(
		sin(dot(p, vec2(127.1, 311.7))) * 43758.5453
	);
}

void sky() {
	vec3 direction = normalize(EYEDIR);

	float elevation = max(direction.y, 0.0);

	vec3 color = mix(
		horizon_color.rgb,
		zenith_color.rgb,
		pow(elevation, 0.55)
	);

	// Warm horizon during sunrise and sunset.
	float sun_alignment = max(
		dot(direction, sun_direction),
		0.0
	);

	float sunset = pow(sun_alignment, 6.0)
		* twilight
		* (1.0 - elevation);

	color = mix(
		color,
		vec3(0.95, 0.30, 0.08),
		sunset * 0.65
	);

	// Sun disk and atmospheric halo.
	float sun_dot = dot(direction, sun_direction);

	float sun_disk = smoothstep(
		0.99965,
		0.99985,
		sun_dot
	);

	float sun_glow = pow(
		max(sun_dot, 0.0),
		64.0
	);

	color += vec3(1.0, 0.72, 0.35)
		* sun_glow * daylight * 0.45;

	color += vec3(1.0, 0.92, 0.70)
		* sun_disk * 2.0;

	// Moon.
	float moon_dot = dot(direction, moon_direction);

	float moon_disk = smoothstep(
		0.99965,
		0.99985,
		moon_dot
	);

	float moon_glow = pow(
		max(moon_dot, 0.0),
		100.0
	);

	color += vec3(0.55, 0.65, 0.85)
		* moon_glow * (1.0 - daylight) * 0.15;

	color += vec3(0.85, 0.89, 0.95)
		* moon_disk * (1.0 - daylight);

	// Procedural stars.
	vec2 star_uv = SKY_COORDS * vec2(900.0, 450.0);

	vec2 cell = floor(star_uv);
	vec2 local = fract(star_uv) - 0.5;

	float random_value = hash(cell);

	float star = step(0.997, random_value)
		* (1.0 - smoothstep(
			0.04,
			0.22,
			length(local)
		));

	star *= pow(1.0 - daylight, 3.0);
	star *= smoothstep(0.0, 0.15, direction.y);

	color += vec3(0.85, 0.90, 1.0) * star;

	COLOR = color;
}
