shader_type spatial;

render_mode cull_disabled, shadows_disabled,
    diffuse_lambert, specular_schlick_ggx;

uniform vec4 deep_color : source_color =
    vec4(0.075, 0.17, 0.19, 1.0);

uniform vec4 shallow_color : source_color =
    vec4(0.18, 0.27, 0.23, 1.0);

uniform vec4 sky_color : source_color =
    vec4(0.22, 0.29, 0.36, 1.0);

uniform vec2 lake_radius = vec2(175.0, 110.0);

uniform float wave_speed = 0.35;
uniform float wave_strength = 0.045;
uniform float night_visibility = 0.08;

uniform bool glints_enabled = false;
uniform float glint_strength = 0.15;
uniform float glint_focus = 24.0;

uniform int water_quality = 0;
uniform bool shader_optimization = false;


varying vec2 local_position;


void vertex() {
    local_position = VERTEX.xz;
}


void fragment() {
    vec2 p = local_position;

    float t = TIME * wave_speed;

    float wa = 0.0;
    float wb = 0.0;
    float wc = 0.0;

    vec2 slope = vec2(0.0);

    if (water_quality < 2) {
        float a =
            dot(p, vec2(0.73, 0.31)) + t;

        wa = cos(a);

        slope = vec2(0.73, 0.31) * wa * 0.55;

        if (water_quality == 0) {
            float b =
                dot(p, vec2(-0.19, 1.07))
                - t * 0.83;

            float c =
                dot(p, vec2(0.13, -0.27))
                + t * 0.41;

            wb = cos(b);
            wc = cos(c);

            slope +=
                vec2(-0.19, 1.07) * wb * 0.30
                + vec2(0.13, -0.27) * wc * 0.15;
        }
    }

    vec3 wave_normal = normalize(vec3(
        -slope.x * wave_strength,
        1.0,
        -slope.y * wave_strength
    ));

    vec3 view_normal = normalize(
        (VIEW_MATRIX * vec4(
            wave_normal, 0.0
        )).xyz
    );

    NORMAL = view_normal;

    float shallow = COLOR.r;

    if (!shader_optimization) {
        vec2 local = p / lake_radius;

        float angle = atan(local.y, local.x);

        float variation =
            sin(angle * 3.0) * 0.07
            + cos(angle * 5.0) * 0.04
            + sin(angle * 7.0) * 0.025;

        float distance_to_center =
            length(local) / (1.0 + variation);

        shallow = smoothstep(
            0.78,
            1.0,
            distance_to_center
        );
    }

    vec3 water = mix(
        deep_color.rgb,
        shallow_color.rgb,
        shallow * 0.85
    );

    // Soft simulated sky reflection.
    float fresnel = 1.0 - clamp(
        dot(view_normal, normalize(VIEW)),
        0.0,
        1.0
    );

    fresnel = fresnel * fresnel * fresnel;

    water = mix(
        water,
        sky_color.rgb,
        fresnel * 0.45
    );

    // Subtle variation instead of a checker pattern.
    float ripples =
        wa * 0.45
        + wb * 0.35
        + wc * 0.20;

    water *= 1.0 + ripples * 0.025;

    ALBEDO = water;
    EMISSION = water * night_visibility;

    ROUGHNESS = 0.32;
    SPECULAR = 0.55;
    METALLIC = 0.0;
}


void light() {
    float ndotl = max(dot(NORMAL, LIGHT), 0.0);

    // Basic diffuse lighting.
    DIFFUSE_LIGHT +=
        ALBEDO * LIGHT_COLOR * ATTENUATION
        * ndotl / PI;

    if (
        LIGHT_IS_DIRECTIONAL
        && water_quality < 2
    ) {
        vec3 halfway = normalize(LIGHT + VIEW);

        float alignment = max(
            dot(NORMAL, halfway),
            0.0
        );

        float highlight = pow(
            alignment,
            glints_enabled ? glint_focus : 32.0
        );

        float strength =
            (glints_enabled ? glint_strength : 0.15)
            * (water_quality == 0 ? 1.0 : 0.35);

        SPECULAR_LIGHT +=
            LIGHT_COLOR
            * ATTENUATION
            * highlight
            * strength
            * smoothstep(0.0, 0.08, ndotl);
    }
}
