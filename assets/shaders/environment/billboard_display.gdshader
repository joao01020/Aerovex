shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int display_mode = 0;
uniform float animation_time = 0.0;
uniform float brightness = 1.0;


float hash_value(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


float segment_distance(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;

    float h = clamp(
        dot(pa, ba) / max(dot(ba, ba), 0.00001),
        0.0, 1.0
    );

    return length(pa - ba * h);
}


vec2 project_vertex(vec3 p, float t) {
    float a = t * 0.65;
    float b = t * 0.42;

    p = vec3(
        p.x * cos(a) - p.z * sin(a),
        p.y,
        p.x * sin(a) + p.z * cos(a)
    );

    p = vec3(
        p.x,
        p.y * cos(b) - p.z * sin(b),
        p.y * sin(b) + p.z * cos(b)
    );

    return p.xy * 0.85 / (4.0 - p.z);
}


float code_rain(vec2 uv, float t) {
    vec2 grid = uv * vec2(64.0, 27.0);
    float column = floor(grid.x);

    float seed = hash_value(vec2(column, 7.0));
    float speed = 4.0 + seed * 9.0;

    grid.y -= t * speed + seed * 80.0;

    vec2 cell = floor(grid);
    vec2 local = fract(grid);

    float trail = mod(cell.y, 18.0);
    float intensity = exp(-trail * 0.19);

    vec2 pixel = floor(local * vec2(5.0, 7.0));

    float character = hash_value(
        cell + pixel * vec2(13.7, 19.3)
    );

    float glyph = step(0.47, character);

    float margin =
        step(0.12, local.x) *
        step(local.x, 0.88) *
        step(0.08, local.y) *
        step(local.y, 0.92);

    return glyph * margin * intensity;
}


float rotating_cube(vec2 uv, float t) {
    vec2 p = (uv - 0.5) * vec2(2.363636, 1.0);

    vec2 vertices[8];

    for (int i = 0; i < 8; i++) {
        vec3 vertex = vec3(
            float(i % 2) * 2.0 - 1.0,
            float((i / 2) % 2) * 2.0 - 1.0,
            float((i / 4) % 2) * 2.0 - 1.0
        );

        vertices[i] = project_vertex(vertex, t);
    }

    float distance_value = 10.0;

    for (int i = 0; i < 8; i++) {
        if (i % 2 == 0) {
            distance_value = min(
                distance_value,
                segment_distance(p, vertices[i], vertices[i + 1])
            );
        }

        if ((i / 2) % 2 == 0) {
            distance_value = min(
                distance_value,
                segment_distance(p, vertices[i], vertices[i + 2])
            );
        }

        if (i < 4) {
            distance_value = min(
                distance_value,
                segment_distance(p, vertices[i], vertices[i + 4])
            );
        }
    }

    float line = 1.0 - smoothstep(
        0.002, 0.005, distance_value
    );

    float glow = exp(-distance_value * 100.0) * 0.35;

    return line + glow;
}


void fragment() {
    vec3 color = vec3(0.035, 0.05, 0.07);

    if (display_mode == 1) {
        float rain = code_rain(UV, animation_time);

        color = vec3(0.012, 0.025, 0.018);
        color += vec3(0.18, 0.95, 0.42) * rain;
    }

    if (display_mode == 2) {
        float cube = rotating_cube(UV, animation_time);

        color += vec3(0.32, 0.78, 0.95) * cube;
    }

    ALBEDO = color * brightness;
}
