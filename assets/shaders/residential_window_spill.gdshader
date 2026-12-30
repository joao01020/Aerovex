shader_type spatial;

render_mode unshaded, blend_add,
    depth_draw_never, cull_disabled;

uniform vec4 warm_light : source_color =
    vec4(1.0, 0.76, 0.43, 1.0);

uniform float daylight = 0.0;
uniform float lit_fraction = 0.60;

uniform float wall_strength = 0.18;
uniform float ground_strength = 0.13;

uniform float ground_y = 0.025;

varying flat vec2 window_data;

uniform int window_activity_bits[11];

uniform vec4 white_light : source_color =
    vec4(0.93, 0.96, 1.0, 1.0);

varying flat float window_tint;

varying flat float surface_kind;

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

    surface_kind = UV2.x;

    // Place ground illumination on terrain.
    if (surface_kind > 0.5) {
        VERTEX.y = ground_y - MODEL_MATRIX[3].y;
    }

    // Collapse inactive geometry.
    if (
        window_data.x < 0.5
        || daylight >= 0.65
    ) {
        VERTEX = vec3(0.0);
    }
}

void fragment() {
    float night = 1.0 - smoothstep(
        0.08, 0.65, daylight
    );

    float active_window = window_data.x;

    float intensity = mix(
        0.65, 1.0, window_data.y
    );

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


    vec2 p = UV * 2.0 - 1.0;

    float light_mask = 0.0;

    if (surface_kind < 0.5) {
        // Soft illumination around the window.

        vec2 position = abs(
            p * vec2(1.13, 1.12)
        );

        vec2 outside_window = max(
            position - vec2(0.56, 0.74),
            vec2(0.0)
        );

        float distance_to_window =
            length(outside_window);

        float inner_fade = smoothstep(
            0.0, 0.045,
            distance_to_window
        );

        float outer_fade = 1.0 - smoothstep(
            0.06, 0.50,
            distance_to_window
        );

        float border_fade = 1.0 - smoothstep(
            0.76, 1.0,
            max(abs(p.x), abs(p.y))
        );

        light_mask =
            inner_fade
            * outer_fade
            * border_fade
            * wall_strength;

    } else {
        // Soft light projected onto the ground.

        float lateral_fade = 1.0 - smoothstep(
            0.15, 1.0, abs(p.x)
        );

        float near_fade = smoothstep(
            0.0, 0.18, UV.y
        );

        float far_fade = 1.0 - smoothstep(
            0.20, 1.0, UV.y
        );

        light_mask =
            lateral_fade
            * near_fade
            * far_fade
            * ground_strength;
    }

    ALBEDO = warm;

    ALPHA =
        light_mask
        * night
        * active_window
        * intensity;
}
