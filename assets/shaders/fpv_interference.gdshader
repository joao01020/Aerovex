shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture :
	hint_screen_texture, filter_linear;

uniform float interference : hint_range(0.0, 1.0) = 0.0;

float noise(vec2 p) {
	return fract(
		sin(dot(p, vec2(12.9898, 78.233)))
		* 43758.5453
	);
}

void fragment() {
	vec2 uv = SCREEN_UV;

	float line = floor(uv.y * 100.0);

	float distortion = noise(
		vec2(line, floor(TIME * 25.0))
	);

	uv.x += (distortion - 0.5)
		* interference * 0.12;

	float separation = interference * 0.008;

	float red = texture(
		screen_texture,
		uv + vec2(separation, 0.0)
	).r;

	float green = texture(
		screen_texture, uv
	).g;

	float blue = texture(
		screen_texture,
		uv - vec2(separation, 0.0)
	).b;

	vec3 image = vec3(red, green, blue);

	float grain = noise(
		uv * 900.0 + TIME * 100.0
	);

	image += (grain - 0.5)
		* interference * 0.45;

	float scanline = sin(uv.y * 800.0);

	image -= scanline * interference * 0.08;

	COLOR = vec4(
		clamp(image, 0.0, 1.0),
		1.0
	);
}
