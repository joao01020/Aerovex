shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D scene_01 : source_color, filter_linear;
uniform sampler2D scene_02 : source_color, filter_linear;
uniform sampler2D scene_03 : source_color, filter_linear;

uniform float brightness : hint_range(0.2, 1.5) = 0.9;
uniform float animation_speed : hint_range(0.5, 2.0) = 1.0;

void fragment() {
    vec2 uv = UV;

    float t = mod(TIME * animation_speed, 12.0);
    float phase = mod(t, 4.0);

    float transition = smoothstep(3.35, 3.95, phase);

    // Small horizontal distortion during scene transitions.
    float glitch = sin(uv.y * 140.0 + TIME * 31.0);
    float glitch_strength = transition * (1.0 - transition);
    vec2 sample_uv = uv;

    sample_uv.x += glitch * glitch_strength * 0.012;
    sample_uv = clamp(sample_uv, vec2(0.001), vec2(0.999));

    vec3 first = texture(scene_01, sample_uv).rgb;
    vec3 second = texture(scene_02, sample_uv).rgb;
    vec3 third = texture(scene_03, sample_uv).rgb;

    vec3 color;

    if (t < 4.0) {
        color = mix(first, second, transition);
    } else if (t < 8.0) {
        color = mix(second, third, transition);
    } else {
        color = mix(third, first, transition);
    }

    // Gentle neon pulse.
    float pulse = 0.94 + 0.06 * sin(TIME * 2.6);

    // Animated rings behind the advertisement.
    float radial = length(
        (uv - vec2(0.5, 0.55)) * vec2(1.0, 0.65)
    );

    float rings = pow(
        max(sin(radial * 38.0 - TIME * 1.8), 0.0),
        5.0
    );

    // Moving LED scan.
    float scan_position = fract(TIME * 0.12);
    float scan = exp(-abs(uv.y - scan_position) * 85.0);

    color *= brightness * pulse;
    color += vec3(0.18, 0.03, 0.28) * rings * 0.12;
    color += vec3(0.8, 0.12, 0.55) * scan * 0.12;

    ALBEDO = color;
}
