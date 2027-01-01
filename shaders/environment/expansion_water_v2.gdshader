shader_type spatial;

render_mode cull_disabled, shadows_disabled,
    diffuse_lambert, specular_schlick_ggx;

uniform vec4 deep_color : source_color =
    vec4(0.045, 0.19, 0.25, 1.0);

uniform vec4 shallow_color : source_color =
    vec4(0.17, 0.36, 0.32, 1.0);

uniform vec4 sky_color : source_color =
    vec4(0.19, 0.32, 0.43, 1.0);

uniform vec2 lake_radius = vec2(175.0, 110.0);

uniform float wave_speed = 0.65;
uniform float wave_strength = 0.12;
uniform float night_visibility = 0.12;

varying vec2 local_position;

void vertex() {
    local_position = VERTEX.xz;
}

void fragment() {
    vec2 p = local_position;

    // Two intersecting wave directions.
    float phase_a =
        dot(p, vec2(0.85, 0.32))
        + TIME * wave_speed;

    float phase_b =
        dot(p, vec2(-0.28, 1.15))
        - TIME * wave_speed * 0.73;

    float wave_a = sin(phase_a);
    float wave_b = sin(phase_b);

    // Procedural surface normals.
    vec3 wave_normal = normalize(vec3(
        cos(phase_a) * wave_strength,
        1.0,
        cos(phase_b) * wave_strength
    ));

    vec3 view_normal = normalize(
        (VIEW_MATRIX * vec4(
            wave_normal, 0.0
        )).xyz
    );

    NORMAL = view_normal;

    // Approximate irregular shoreline.
    vec2 local = p / lake_radius;

    float angle = atan(local.y, local.x);

    float variation =
        sin(angle * 3.0) * 0.07
        + cos(angle * 5.0) * 0.04
        + sin(angle * 7.0) * 0.025;

    float distance_to_center =
        length(local) / (1.0 + variation);

    float shallow = smoothstep(
        0.65,
        1.0,
        distance_to_center
    );

    vec3 water = mix(
        deep_color.rgb,
        shallow_color.rgb,
        shallow
    );

    // Simulated sky reflection.
    float fresnel = 1.0 - clamp(
        dot(view_normal, normalize(VIEW)),
        0.0,
        1.0
    );

    fresnel = fresnel * fresnel * fresnel;

    water = mix(
        water,
        sky_color.rgb,
        fresnel * 0.42
    );

    float ripples =
        (wave_a * wave_b) * 0.5 + 0.5;

    water *= mix(0.90, 1.10, ripples);

    ALBEDO = water;

    // Minimum visibility during nighttime.
    EMISSION = water * night_visibility;

    // Existing sun and moon provide highlights.
    ROUGHNESS = 0.24;
    SPECULAR = 0.65;
    METALLIC = 0.0;
}
