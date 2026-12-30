shader_type spatial;

uniform vec4 base_glass : source_color =
    vec4(0.208, 0.294, 0.376, 1.0);

uniform vec4 warm_light : source_color =
    vec4(1.0, 0.76, 0.43, 1.0);

uniform float daylight : hint_range(0.0, 1.0) = 0.0;

uniform float lit_fraction : hint_range(0.0, 1.0) = 0.60;

varying flat vec2 window_data;

uniform int window_activity_bits[11];

uniform vec4 white_light : source_color =
    vec4(0.93, 0.96, 1.0, 1.0);

varying flat float window_tint;


float window_hash(vec3 p) {
    return fract(
        sin(dot(p, vec3(127.1, 311.7, 74.7)))
        * 43758.5453
    );
}

void vertex() {
    vec3 p = floor(
        MODEL_MATRIX[3].xyz * 10.0 + vec3(0.5)
    );


    float selected = step(
        window_hash(p), lit_fraction
    );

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
        window_hash(p + vec3(19.0, 7.0, 31.0))
    );
}

void fragment() {
    float night = 1.0 - smoothstep(
        0.08, 0.65, daylight
    );

    float glow = window_data.x * night;

    vec3 warm = mix(
        warm_light.rgb * vec3(1.0, 0.84, 0.68),
        warm_light.rgb,
        window_data.y
    );

    warm = mix(
        warm,
        white_light.rgb,
        smoothstep(0.60, 0.72, window_tint)
    );


    float intensity = mix(
        0.65, 1.0, window_data.y
    );

    // NATURAL_RESIDENTIAL_WINDOW

    float border = min(
        min(UV.x, 1.0 - UV.x),
        min(UV.y, 1.0 - UV.y)
    );

    float edge_fade = mix(
        0.65, 1.0,
        smoothstep(0.0, 0.15, border)
    );

    float vertical_light = mix(
        0.72, 1.0,
        smoothstep(0.0, 0.9, 1.0 - UV.y)
    );

    float curtain_detail = mix(
        0.88, 1.0,
        smoothstep(
            0.10, 0.40,
            abs(UV.x - 0.5)
        )
    );

    float interior =
        edge_fade
        * vertical_light
        * curtain_detail;

    ALBEDO = mix(
        base_glass.rgb,
        warm * 0.24 * interior,
        glow
    );

    METALLIC = mix(0.35, 0.0, glow);

    ROUGHNESS = mix(0.22, 0.65, glow);

    EMISSION = warm * glow * intensity * interior;
}
