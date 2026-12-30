shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float brightness : hint_range(0.0, 1.0) = 0.55;
uniform float refresh_rate = 24.0;
uniform vec2 resolution = vec2(256.0, 144.0);

float hash_noise(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
    float frame = floor(TIME * refresh_rate);
    vec2 pixel = floor(UV * resolution);

    float noise = hash_noise(
        pixel + vec2(frame * 13.0, frame * 7.0)
    );

    float scanline = mod(pixel.y, 2.0) * 0.10;

    float interference = sin(
        UV.y * 45.0 - TIME * 5.0
    ) * 0.08;

    float value = clamp(
        noise + interference - scanline,
        0.0,
        1.0
    );

    ALBEDO = vec3(value * brightness);
}
