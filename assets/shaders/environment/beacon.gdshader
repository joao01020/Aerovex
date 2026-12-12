shader_type spatial;
render_mode unshaded, shadows_disabled;

varying vec2 beacon_parameters;

void vertex() {
    beacon_parameters = COLOR.rg;
}

void fragment() {
    float period = mix(2.0, 4.0, beacon_parameters.x);
    float phase = beacon_parameters.y;

    float cycle = fract(TIME / period + phase);
    float pulse = 1.0 - smoothstep(0.12, 0.20, cycle);

    ALBEDO = mix(
        vec3(0.12, 0.005, 0.005),
        vec3(1.0, 0.025, 0.01),
        pulse
    );

    EMISSION = vec3(1.0, 0.015, 0.005) * pulse * 3.0;
}
