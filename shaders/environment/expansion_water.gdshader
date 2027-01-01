shader_type spatial;

render_mode cull_disabled, shadows_disabled,
    specular_disabled;

uniform vec4 deep_color : source_color =
    vec4(0.025, 0.12, 0.16, 1.0);

uniform vec4 surface_color : source_color =
    vec4(0.09, 0.27, 0.29, 1.0);

uniform float wave_speed = 0.65;
uniform float wave_strength = 0.08;

void fragment() {
    float wave_a = sin(
        UV.x * 13.0
        + UV.y * 5.0
        + TIME * wave_speed
    );

    float wave_b = sin(
        UV.y * 17.0
        - UV.x * 4.0
        - TIME * wave_speed * 0.7
    );

    float ripples = (
        wave_a * wave_b
    ) * 0.5 + 0.5;

    float fresnel = pow(
        1.0 - abs(dot(
            normalize(NORMAL),
            normalize(VIEW)
        )),
        3.0
    );

    vec3 water = mix(
        deep_color.rgb,
        surface_color.rgb,
        fresnel * 0.75 + ripples * wave_strength
    );

    ALBEDO = water;
    ROUGHNESS = 0.85;
    METALLIC = 0.0;
}
