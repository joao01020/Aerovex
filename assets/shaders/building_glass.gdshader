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

float hash(vec2 p) {
	return fract(
		sin(dot(p, vec2(127.1, 311.7))) * 43758.5453
	);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);

	vec2 u = f * f * (3.0 - 2.0 * f);

	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(
			hash(i + vec2(0.0, 1.0)),
			hash(i + vec2(1.0, 1.0)),
			u.x
		),
		u.y
	);
}

uniform float daylight : hint_range(0.0, 1.0) = 1.0;


// COMMERCIAL_WINDOW_LIGHTING

uniform float lit_fraction : hint_range(0.0, 1.0) = 0.06;

uniform vec4 office_light : source_color =
    vec4(1.0, 0.86, 0.65, 1.0);

varying flat vec2 window_data;

uniform int window_activity_bits[11];

uniform vec4 white_light : source_color =
    vec4(0.93, 0.96, 1.0, 1.0);

varying flat float window_tint;

varying vec2 pane_uv;

float window_hash(vec3 p) {
    return fract(
        sin(dot(p, vec3(127.1, 311.7, 74.7)))
        * 43758.5453
    );
}

void vertex() {
    float axis_x = length(MODEL_MATRIX[0].xyz);
    float axis_z = length(MODEL_MATRIX[2].xyz);

    pane_uv = vec2(
        (axis_x > axis_z ? VERTEX.x : VERTEX.z) + 0.5,
        VERTEX.y + 0.5
    );

    vec3 p = floor(
        MODEL_MATRIX[3].xyz * 10.0 + vec3(0.5)
    );

    float height = length(MODEL_MATRIX[1].xyz);

    float width = max(
        length(MODEL_MATRIX[0].xyz),
        length(MODEL_MATRIX[2].xyz)
    );

    float eligible =
        step(0.45, height)
        * step(height, 3.5)
        * step(0.45, width)
        * step(width, 5.0);

    // NIGHT_WINDOW_PROFILES

    float selected =
        step(window_hash(p), lit_fraction) * eligible;

    // Instance alpha encodes the lighting profile.


    int code = int(floor(COLOR.a * 255.0 + 0.5));

    if (code >= 2 && code <= 253) {

        int index = code - 2;
        int word = index / 24;
        int bit = index % 24;

        int initial_state = index % 2;

        int phase =
            (window_activity_bits[word] >> bit) & 1;

        selected = float(initial_state ^ phase);

    } else if (code <= 1) {

        selected = float(code);
    }

    window_tint = window_hash(
        p + vec3(43.0, 13.0, 5.0)
    );


    window_data = vec2(
        selected,
        window_hash(p + vec3(11.0, 23.0, 7.0))
    );
}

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

        // Night window illumination.

        float night_factor = 1.0 - smoothstep(
                0.08, 0.65, daylight
        );

        float window_glow =
                window_data.x * night_factor;

        // NATURAL_WINDOW_INTERIOR

        if (window_glow > 0.001) {

            vec3 indoor_color = mix(
                office_light.rgb,
                white_light.rgb,
                smoothstep(
                    0.42, 0.55, window_tint
                )
            );

            float border = min(
                min(pane_uv.x, 1.0 - pane_uv.x),
                min(pane_uv.y, 1.0 - pane_uv.y)
            );

            float edge_fade = mix(
                0.60, 1.0,
                smoothstep(0.0, 0.13, border)
            );

            float vertical_light = mix(
                0.68, 1.0,
                smoothstep(0.0, 0.85, pane_uv.y)
            );

            float division = smoothstep(
                0.018, 0.055,
                abs(pane_uv.x - 0.52)
            );

            float interior_detail = mix(
                1.0,
                mix(0.82, 1.0, division),
                step(0.67, window_data.y)
            );

            float brightness = mix(
                0.48, 0.80, window_data.y
            );

            indoor_color *=
                edge_fade
                * vertical_light
                * interior_detail
                * brightness;

            ALBEDO = mix(
                ALBEDO,
                indoor_color,
                window_glow * (
                    0.86 - fresnel * 0.20
                )
            );
        }
}
