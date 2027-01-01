shader_type spatial;

render_mode unshaded, cull_disabled, shadows_disabled;

uniform float bass : hint_range(0.0, 1.0) = 0.0;
uniform float treble : hint_range(0.0, 1.0) = 0.0;

uniform vec4 eye_color : source_color = vec4(
    0.12, 0.85, 0.42, 1.0
);

float hash(vec2 p) {
    return fract(
        sin(dot(p, vec2(127.1, 311.7))) * 43758.5453
    );
}

float binary_digit(vec2 p, float digit) {
    vec2 q = abs(p - vec2(0.5));

    float zero = 1.0 - smoothstep(
        0.04, 0.09,
        abs(length(q * vec2(1.4, 0.9)) - 0.29)
    );

    float one = 1.0 - smoothstep(
        0.05, 0.11, q.x
    );

    one *= 1.0 - step(0.36, q.y);

    return mix(zero, one, digit);
}

void fragment() {
    vec2 uv = UV;
    float t = TIME;

    float band = floor(uv.y * 65.0);
    float noise = hash(vec2(band, floor(t * 18.0)));

    float glitch = step(0.94, noise) * treble;

    uv.x += (noise - 0.5) * glitch * 0.045;

    vec2 p = (uv - 0.5) * vec2(1.7778, 1.0);

    // Occasional smooth blink.
    float blink = 1.0 - 0.97 * pow(
        max(0.0, cos(t * 0.83)),
        180.0
    );

    float lid_height = max(
        0.0,
        0.29 * (1.0 - pow(abs(p.x) / 0.76, 1.7))
    ) * blink;

    float eye_mask = 1.0 - smoothstep(
        lid_height - 0.006,
        lid_height + 0.006,
        abs(p.y)
    );

    eye_mask *= 1.0 - smoothstep(
        0.74, 0.76, abs(p.x)
    );

    float r = length(p);
    float angle = atan(p.y, p.x);

    float pupil_radius = 0.075 + bass * 0.035;

    float iris = (
        smoothstep(pupil_radius, pupil_radius + 0.008, r)
        * (1.0 - smoothstep(0.225, 0.24, r))
    );

    float fibers = pow(
        0.5 + 0.5 * sin(
            angle * 112.0
            + sin(angle * 31.0) * 2.0
            + r * 18.0
            + t * 0.25
        ),
        3.0
    );

    float rings = 0.5 + 0.5 * sin(
        r * 155.0 - t * 1.4
    );

    vec2 grid = vec2(
        angle / 6.2831853 * 64.0 + t * 0.45,
        r * 95.0
    );

    float digit = step(
        0.5,
        hash(floor(grid))
    );

    float binary = binary_digit(
        fract(grid),
        digit
    );

    vec3 color = vec3(0.002, 0.005, 0.003);

    vec3 green = eye_color.rgb;

    color += green * eye_mask * 0.025;

    color += green * iris * eye_mask * (
        fibers * 0.50
        + rings * 0.12
        + binary * 0.32
    ) * (0.65 + bass * 0.35);

    // Digital iris outline.
    float iris_edge = 1.0 - smoothstep(
        0.002, 0.008, abs(r - 0.238)
    );

    color += green * iris_edge * eye_mask * 0.55;

    // Pupil outline.
    float pupil_edge = 1.0 - smoothstep(
        0.002, 0.006, abs(r - pupil_radius)
    );

    color += green * pupil_edge * eye_mask * 0.65;

    // Upper and lower eyelids.
    float outline = 1.0 - smoothstep(
        0.002, 0.006,
        abs(abs(p.y) - lid_height)
    );

    outline *= 1.0 - smoothstep(
        0.70, 0.76, abs(p.x)
    );

    color += green * outline * 0.45;

    // Subtle digital interference.
    color += vec3(0.35, 0.04, 0.65)
        * glitch * eye_mask * 0.18;

    float scanline = 0.91 + 0.09 * sin(
        UV.y * 900.0
    );

    ALBEDO = clamp(color * scanline, 0.0, 1.0);
}
