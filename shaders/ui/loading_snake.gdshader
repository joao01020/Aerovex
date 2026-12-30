shader_type canvas_item;
render_mode unshaded;

uniform float cycle_duration = 1.7;
uniform float snake_length = 0.30;

void fragment() {
    vec4 modulation = COLOR;

    float phase = fract(TIME / cycle_duration);

    float head = phase * (1.10 + snake_length);

    float distance_from_head = head - UV.x;

    float tail = 1.0 - smoothstep(
        0.0,
        snake_length,
        distance_from_head
    );

    float front = smoothstep(
        0.0,
        0.012,
        distance_from_head
    );

    float intensity = pow(tail, 1.8) * front;

    vec3 green = mix(
        vec3(0.10, 0.55, 0.28),
        vec3(0.55, 1.0, 0.70),
        pow(tail, 3.0)
    );

    float edge = smoothstep(0.0, 0.012, UV.x)
        * (1.0 - smoothstep(0.988, 1.0, UV.x));

    COLOR = vec4(
        green,
        intensity * edge
    ) * modulation;
}
